//
//  CoreDataStack.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData

@MainActor
@Observable
final class CoreDataStack {
    var context: NSManagedObjectContext {
        container.viewContext
    }
    
    var isReady: Bool {
        failure == nil
    }
    
    private(set) var failure: StoreFailure?
    
    @ObservationIgnored private var reloads: [@MainActor () -> Void] = []
    @ObservationIgnored private var localChanges: [@MainActor () -> Void] = []
    
    private var clock: SyncClock {
        fixedClock ?? SyncClock(installID: UserDefaults.standard.string(forKey: AppStorageKey.installID.key))
    }
    
    static let shared = CoreDataStack(upgrades: DataUpgrade.allCases)
    static let modelURL = Bundle(for: CoreDataStack.self).url(forResource: ModelVersion.modelName, withExtension: "momd")
    
    private static let model = modelURL.flatMap(NSManagedObjectModel.init(contentsOf:)) ?? NSManagedObjectModel()
    
    private let container: NSPersistentContainer
    private let upgrades: [DataUpgrade]
    private let fixedClock: SyncClock?
    private let sqliteFull = 13
    
    init(storeURL: URL? = nil, upgrades: [DataUpgrade] = [], clock: SyncClock? = nil) {
        container = NSPersistentContainer(name: ModelVersion.modelName, managedObjectModel: Self.model)
        self.upgrades = upgrades
        fixedClock = clock
        
        if let storeURL {
            container.persistentStoreDescriptions = [NSPersistentStoreDescription(url: storeURL)]
        }
        
        load()
    }
    
    func load() {
        guard container.persistentStoreCoordinator.persistentStores.isEmpty else { return }
        
        let wasFailed = failure != nil
        let result = openStore()
        
        if wasFailed, result == nil {
            reloads.forEach { $0() }
        }
        
        failure = result
    }
    
    func erase() {
        let urls = container.persistentStoreDescriptions.compactMap(\.url)
        closeStores()
        
        for url in urls {
            try? container.persistentStoreCoordinator.destroyPersistentStore(at: url, type: .sqlite)
            removeFiles(of: url)
            StoreBackup(storeURL: url, model: Self.model).removeAll()
        }
        
        failure = openStore()
        reloads.forEach { $0() }
    }
    
    func resetData(epoch: Int64) throws {
        guard isReady else { return }
        let previous = try SyncOutbox(context: context).state()
        let clock = previous.clock
        let checksum = previous.modelChecksum
        let settings = try SyncOutbox(context: context).rows(for: [.settings])[.settings]
        let kept = settings.map { (stamps: SyncOutbox.stamps(of: $0), kind: $0.kind, stamp: $0.stamp) }
        
        erase()
        guard isReady else { return }
        
        let outbox = SyncOutbox(context: context)
        let state = try outbox.state()
        state.epoch = epoch
        state.clock = clock
        state.modelChecksum = checksum
        
        if let kept {
            let row = SyncChangeEntity(context: context)
            row.recordType = SyncKey.settings.type
            row.recordID = SyncKey.settings.id
            row.kind = kept.kind
            row.stamp = kept.stamp
            row.revision = 1
            SyncOutbox.setStamps(kept.stamps, of: row)
        }
        
        try save(mode: .untracked)
        reloads.forEach { $0() }
    }
    
    func hasRecords(besides excluded: [NSManagedObject.Type]) -> Bool {
        let skipped = Set(excluded.map { String(describing: $0) })
        
        return Self.model.entities.contains { entity in
            guard let name = entity.name, SyncEntity(entityName: name) != nil, !skipped.contains(name) else { return false }
            let request = NSFetchRequest<NSManagedObject>(entityName: name)
            request.fetchLimit = 1
            return ((try? context.count(for: request)) ?? 0) > 0
        }
    }
    
    func observeChanges(_ reload: @escaping @MainActor () -> Void) {
        reloads.append(reload)
        TimeZoneObserver.shared.observe(reload)
    }
    
    func onLocalChange(_ handler: @escaping @MainActor () -> Void) {
        localChanges.append(handler)
    }
    
    func notifyChanges() {
        reloads.forEach { $0() }
    }
    
    func pendingChanges() -> Int {
        guard isReady else { return 0 }
        return (try? SyncOutbox(context: context).count()) ?? 0
    }
    
    func failedChanges() -> Int {
        guard isReady else { return 0 }
        return (try? SyncOutbox(context: context).count(failedOnly: true)) ?? 0
    }
    
    func prepareSync(model checksum: String) throws {
        guard isReady else { return }
        let outbox = SyncOutbox(context: context)
        let state = try outbox.state()
        
        if state.modelChecksum != checksum {
            state.modelChecksum = checksum
            state.cursor = 0
        }
        
        try outbox.all().filter(\.isFailed).forEach { $0.isFailed = false }
        try save(mode: .untracked)
    }
    
    func recordSettingsChange(_ fields: Set<String>) throws {
        guard isReady, !fields.isEmpty else { return }
        let outbox = SyncOutbox(context: context)
        let state = try outbox.state()
        let existing = try outbox.rows(for: [.settings])[.settings]
        let stamp = clock.next(after: state.clock)
        outbox.record(existing == nil ? .insert : .patch, key: .settings, fields: fields, stamp: stamp, into: existing)
        state.clock = stamp
        try commit(mode: .untracked)
        localChanges.forEach { $0() }
    }
    
    func fetch<Entity: NSManagedObject>(
        _ type: Entity.Type,
        sortedBy key: String
    ) throws -> [Entity] {
        try fetch(type, sortedBy: [NSSortDescriptor(key: key, ascending: true)])
    }
    
    func fetch<Entity: NSManagedObject>(
        _ type: Entity.Type,
        predicate: NSPredicate? = nil,
        sortedBy sort: [NSSortDescriptor],
        prefetching keyPaths: [String] = [],
        limit: Int = 0
    ) throws -> [Entity] {
        let request = NSFetchRequest<Entity>(entityName: String(describing: type))
        request.predicate = predicate
        request.sortDescriptors = sort
        request.relationshipKeyPathsForPrefetching = keyPaths
        request.fetchLimit = limit
        return try context.fetch(request)
    }
    
    func distinctValues<Entity: NSManagedObject>(
        of key: String,
        in type: Entity.Type,
        predicate: NSPredicate? = nil
    ) throws -> [String] {
        let request = NSFetchRequest<NSDictionary>(entityName: String(describing: type))
        request.predicate = predicate
        request.resultType = .dictionaryResultType
        request.propertiesToFetch = [key]
        request.returnsDistinctResults = true
        return try context.fetch(request).compactMap { $0[key] as? String }
    }
    
    func count<Entity: NSManagedObject>(of type: Entity.Type) throws -> Int {
        try context.count(for: NSFetchRequest<Entity>(entityName: String(describing: type)))
    }
    
    func first<Entity: NSManagedObject>(_ type: Entity.Type, id: UUID) throws -> Entity? {
        let request = NSFetchRequest<Entity>(entityName: String(describing: type))
        request.predicate = NSPredicate(format: "id == %@", id as NSUUID)
        request.fetchLimit = 1
        return try context.fetch(request).first
    }
    
    func save() throws {
        try save(mode: .tracked)
    }
    
    func save(mode: SyncMode) throws {
        guard isReady else { throw StoreFailure.unavailable }
        guard context.hasChanges else { return }
        try commit(mode: mode)
    }
    
    private func openStore() -> StoreFailure? {
        guard
            let modelURL = Self.modelURL,
            let description = container.persistentStoreDescriptions.first,
            let storeURL = description.url
        else { return .invalidModel }
        
        let plan = MigrationPlan(modelURL: modelURL)
        guard plan.isValid else { return .invalidModel }
        
        let backup = StoreBackup(storeURL: storeURL, model: Self.model)
        
        do {
            try backup.prepare()
        } catch {
            return .noSpace
        }
        
        if let manager = plan.manager() {
            description.setOption(manager, forKey: NSPersistentStoreStagedMigrationManagerOptionKey)
        }
        
        var loadError: Error?
        container.loadPersistentStores { _, error in loadError = error }
        
        do {
            if let loadError { throw loadError }
            try upgradeData()
        } catch {
            closeStores()
            try? backup.restore()
            return isOutOfSpace(error) ? .noSpace : .load
        }
        
        backup.removeAll()
        return nil
    }
    
    private func upgradeData() throws {
        let coordinator = container.persistentStoreCoordinator
        guard let store = coordinator.persistentStores.first, !store.isReadOnly else { return }
        
        var metadata = coordinator.metadata(for: store)
        let done = metadata[DataUpgrade.metadataKey] as? Int ?? 0
        let pending = upgrades.filter { $0.rawValue > done }
        
        guard let last = pending.last else { return }
        
        for upgrade in pending {
            try upgrade.run(in: context)
        }
        
        metadata[DataUpgrade.metadataKey] = last.rawValue
        coordinator.setMetadata(metadata, for: store)
        try commit(mode: .untracked)
    }
    
    private func commit(mode: SyncMode) throws {
        let isRecorded: Bool
        
        do {
            context.processPendingChanges()
            isRecorded = try ChangeTracker(clock: clock).record(in: context, mode: mode)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        
        if isRecorded, case .tracked = mode {
            localChanges.forEach { $0() }
        }
    }
    
    private func isOutOfSpace(_ error: Error) -> Bool {
        let error = error as NSError
        let isFull = (error.domain == NSCocoaErrorDomain && error.code == NSFileWriteOutOfSpaceError)
            || (error.domain == NSSQLiteErrorDomain && error.code == sqliteFull)
        
        guard !isFull, let underlying = error.userInfo[NSUnderlyingErrorKey] as? Error else { return isFull }
        return isOutOfSpace(underlying)
    }
    
    private func removeFiles(of url: URL) {
        let folder = url.deletingLastPathComponent()
        let name = url.lastPathComponent
        let support = ".\(url.deletingPathExtension().lastPathComponent)_SUPPORT"
        let files = FileManager.default
        
        for item in [name, name + "-wal", name + "-shm", support] {
            try? files.removeItem(at: folder.appending(path: item))
        }
    }
    
    private func closeStores() {
        let coordinator = container.persistentStoreCoordinator
        context.reset()
        
        for store in coordinator.persistentStores {
            try? coordinator.remove(store)
        }
    }
}
