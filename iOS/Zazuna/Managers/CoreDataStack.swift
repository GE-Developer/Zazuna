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
    @ObservationIgnored private(set) var storeGeneration = 0
    @ObservationIgnored private var reloads: [@MainActor () -> Void] = []
    @ObservationIgnored private var localChanges: [@MainActor () -> Void] = []
    
    var context: NSManagedObjectContext {
        container.viewContext
    }
    
    var isReady: Bool {
        failure == nil
    }
    
    private(set) var failure: StoreFailure?
    
    private var isErasePending = false
    
    private var clock: SyncClock {
        fixedClock ?? SyncClock(installID: UserDefaults.standard.string(forKey: AppStorageKey.installID.key))
    }
    
    static let model = modelURL.flatMap { NSManagedObjectModel(contentsOf: $0) } ?? NSManagedObjectModel()
    
    private static let modelName = "ZazunaContainer"
    private static let modelURL = Bundle(for: CoreDataStack.self).url(forResource: modelName, withExtension: "momd")
    
    private let container: NSPersistentContainer
    private let seedsCategories: Bool
    private let fixedClock: SyncClock?
    private let timeZone: TimeZoneObserver
    private let sqliteFull = 13
    
    init(storeURL: URL? = nil, seedsCategories: Bool = false, clock: SyncClock? = nil, timeZone: TimeZoneObserver? = nil) {
        container = NSPersistentContainer(name: Self.modelName, managedObjectModel: Self.model)
        self.seedsCategories = seedsCategories
        fixedClock = clock
        self.timeZone = timeZone ?? .shared
        
        if let storeURL {
            container.persistentStoreDescriptions = [NSPersistentStoreDescription(url: storeURL)]
        }
        
        load()
        
        self.timeZone.observe { [weak self] in
            self?.notifyChanges()
        }
    }
}

// MARK: - Store
extension CoreDataStack {
    func load() {
        guard container.persistentStoreCoordinator.persistentStores.isEmpty else { return }
        guard !isErasePending else { return erase() }
        
        let wasFailed = failure != nil
        failure = openStore()
        
        if wasFailed, failure == nil {
            reloads.forEach { $0() }
        }
    }
    
    func erase() {
        storeGeneration += 1
        let urls = container.persistentStoreDescriptions.compactMap(\.url)
        closeStores()
        
        isErasePending = !urls.map { eraseFiles(of: $0) }.allSatisfy { $0 }
        failure = isErasePending ? .load : openStore()
        reloads.forEach { $0() }
    }
    
    func resetData(epoch: Int64) throws {
        guard isReady else { return }
        let clock = try SyncOutbox(context: context).state().clock
        let settings = try SyncOutbox(context: context).rows(for: [.settings])[.settings]
        let kept = settings.map { (stamps: SyncOutbox.stamps(of: $0), kind: $0.kind, stamp: $0.stamp) }
        
        erase()
        guard isReady else { return }
        
        let outbox = SyncOutbox(context: context)
        let state = try outbox.state()
        state.epoch = epoch
        state.clock = clock
        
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
            guard let name = entity.name, SyncEntity(entityName: name)?.isRecord == true, !skipped.contains(name) else { return false }
            let request = NSFetchRequest<NSManagedObject>(entityName: name)
            request.fetchLimit = 1
            return ((try? context.count(for: request)) ?? 0) > 0
        }
    }
    
    private func openStore() -> StoreFailure? {
        guard Self.modelURL != nil else { return .load }
        
        var loadError: Error?
        container.loadPersistentStores { _, error in loadError = error }
        
        do {
            if let loadError { throw loadError }
            try seedCategories()
        } catch {
            Log.store.failure("Store not opened", error)
            closeStores()
            return isOutOfSpace(error) ? .noSpace : .load
        }
        
        return nil
    }
    
    private func seedCategories() throws {
        let coordinator = container.persistentStoreCoordinator
        guard seedsCategories, let store = coordinator.persistentStores.first, !store.isReadOnly else { return }
        
        var metadata = coordinator.metadata(for: store)
        guard metadata[CategorySeed.metadataKey] == nil else { return }
        
        CategorySeed.run(in: context)
        metadata[CategorySeed.metadataKey] = true
        coordinator.setMetadata(metadata, for: store)
        try commit(mode: .untracked)
    }
    
    private func isOutOfSpace(_ error: Error) -> Bool {
        let error = error as NSError
        let isFull = (error.domain == NSCocoaErrorDomain && error.code == NSFileWriteOutOfSpaceError)
            || (error.domain == NSSQLiteErrorDomain && error.code == sqliteFull)
        
        guard !isFull, let underlying = error.userInfo[NSUnderlyingErrorKey] as? Error else { return isFull }
        return isOutOfSpace(underlying)
    }
    
    private func eraseFiles(of url: URL) -> Bool {
        let isDestroyed = Log.store.attempt("Store not erased") {
            try container.persistentStoreCoordinator.destroyPersistentStore(at: url, type: .sqlite)
        } != nil
        removeFiles(of: url)
        
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))
        return isDestroyed || attributes?[.type] as? FileAttributeType != .typeRegular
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

// MARK: - Change observers
extension CoreDataStack {
    func observeChanges(_ reload: @escaping @MainActor () -> Void) {
        reloads.append(reload)
    }
    
    func onLocalChange(_ handler: @escaping @MainActor () -> Void) {
        localChanges.append(handler)
    }
    
    func notifyChanges() {
        reloads.forEach { $0() }
    }
}

// MARK: - Sync outbox
extension CoreDataStack {
    func pendingChanges() -> Int {
        guard isReady else { return 0 }
        return Log.sync.attempt("Pending changes not counted") { try SyncOutbox(context: context).count() } ?? 0
    }
    
    func failedChanges() -> Int {
        guard isReady else { return 0 }
        return Log.sync.attempt("Failed changes not counted") { try SyncOutbox(context: context).count(failedOnly: true) } ?? 0
    }
    
    func prepareSync() throws {
        guard isReady else { return }
        try SyncOutbox(context: context).failed().forEach { $0.isFailed = false }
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
}

// MARK: - Fetching
extension CoreDataStack {
    func read<Value: Sendable>(_ body: @escaping @Sendable (NSManagedObjectContext) throws -> Value) async throws -> Value {
        while true {
            guard isReady else { throw StoreFailure.unavailable }
            let generation = storeGeneration
            
            do {
                let value = try await container.performBackgroundTask(body)
                if storeGeneration == generation { return value }
            } catch {
                if storeGeneration == generation { throw error }
            }
        }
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
    
    func distinctValues<Entity: NSManagedObject, Value>(
        of key: String,
        in type: Entity.Type,
        predicate: NSPredicate? = nil
    ) throws -> [Value] {
        let request = NSFetchRequest<NSDictionary>(entityName: String(describing: type))
        request.predicate = predicate
        request.resultType = .dictionaryResultType
        request.propertiesToFetch = [key]
        request.returnsDistinctResults = true
        return try context.fetch(request).compactMap { $0[key] as? Value }
    }
    
    func count<Entity: NSManagedObject>(of type: Entity.Type, predicate: NSPredicate? = nil) throws -> Int {
        let request = NSFetchRequest<Entity>(entityName: String(describing: type))
        request.predicate = predicate
        return try context.count(for: request)
    }
    
    func first<Entity: NSManagedObject>(_ type: Entity.Type, id: UUID) throws -> Entity? {
        let request = NSFetchRequest<Entity>(entityName: String(describing: type))
        request.predicate = NSPredicate(format: "id == %@", id as NSUUID)
        request.fetchLimit = 1
        return try context.fetch(request).first
    }
}

// MARK: - Saving
extension CoreDataStack {
    func save() throws {
        try save(mode: .tracked)
    }
    
    func save(_ changes: () throws -> Void) throws {
        do {
            try changes()
            try save()
        } catch {
            context.rollback()
            throw error
        }
    }
    
    func save(mode: SyncMode) throws {
        guard isReady else { throw StoreFailure.unavailable }
        guard context.hasChanges else { return }
        try commit(mode: mode)
    }
    
    func saveInChunks<Item>(_ items: [Item], size: Int, _ write: ([Item]) throws -> Void) async throws {
        let generation = storeGeneration
        
        for (index, chunk) in items.chunked(into: size).enumerated() {
            if index > 0 {
                await Task.yield()
                guard storeGeneration == generation, isReady, !Task.isCancelled else { throw CancellationError() }
            }
            
            try write(chunk)
        }
    }
    
    func delete<Entity: NSManagedObject>(_ type: Entity.Type, id: UUID) throws -> Bool {
        guard let entity = try first(type, id: id) else { return false }
        context.delete(entity)
        try save()
        return true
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
}

// MARK: - Shared
extension CoreDataStack {
    static var shared: CoreDataStack {
        AppDependencies.scoped?.stack ?? live
    }
    
    private static let live = CoreDataStack(seedsCategories: true)
}
