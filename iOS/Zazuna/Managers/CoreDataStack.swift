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

    static let shared = CoreDataStack(upgrades: DataUpgrade.allCases)
    static let modelURL = Bundle(for: CoreDataStack.self).url(forResource: ModelVersion.modelName, withExtension: "momd")

    private static let model = modelURL.flatMap(NSManagedObjectModel.init(contentsOf:)) ?? NSManagedObjectModel()

    private let container: NSPersistentContainer
    private let upgrades: [DataUpgrade]
    private let sqliteFull = 13

    init(storeURL: URL? = nil, upgrades: [DataUpgrade] = []) {
        container = NSPersistentContainer(name: ModelVersion.modelName, managedObjectModel: Self.model)
        self.upgrades = upgrades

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

    func observeChanges(_ reload: @escaping @MainActor () -> Void) {
        reloads.append(reload)
        TimeZoneObserver.shared.observe(reload)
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
        limit: Int = 0
    ) throws -> [Entity] {
        let request = NSFetchRequest<Entity>(entityName: String(describing: type))
        request.predicate = predicate
        request.sortDescriptors = sort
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
        guard isReady else { throw StoreFailure.unavailable }
        guard context.hasChanges else { return }
        try commit()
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

        description.setOption(plan.manager(), forKey: NSPersistentStoreStagedMigrationManagerOptionKey)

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

        backup.keep()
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
        try commit()
    }

    private func commit() throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    private func isOutOfSpace(_ error: Error) -> Bool {
        let error = error as NSError
        let isFull = (error.domain == NSCocoaErrorDomain && error.code == NSFileWriteOutOfSpaceError)
            || (error.domain == NSSQLiteErrorDomain && error.code == sqliteFull)

        guard !isFull, let underlying = error.userInfo[NSUnderlyingErrorKey] as? Error else { return isFull }
        return isOutOfSpace(underlying)
    }

    private func closeStores() {
        let coordinator = container.persistentStoreCoordinator
        context.reset()

        for store in coordinator.persistentStores {
            try? coordinator.remove(store)
        }
    }
}
