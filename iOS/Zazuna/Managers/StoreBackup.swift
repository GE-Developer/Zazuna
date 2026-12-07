//
//  StoreBackup.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData

struct StoreBackup {
    var pendingURL: URL {
        pendingFolder.appending(path: storeURL.lastPathComponent)
    }
    
    private var folder: URL {
        storeURL.deletingLastPathComponent().appending(path: "StoreBackup")
    }
    
    private var pendingFolder: URL {
        folder.appending(path: "Pending")
    }
    
    private var partialFolder: URL {
        folder.appending(path: "Partial")
    }
    
    private var hasPending: Bool {
        files.fileExists(atPath: pendingURL.path(percentEncoded: false))
    }
    
    private var metadata: [String: Any]? {
        try? NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: storeURL)
    }
    
    private var needsMigration: Bool {
        metadata.map { !model.isConfiguration(withName: nil, compatibleWithStoreMetadata: $0) } ?? false
    }
    
    private var isCurrent: Bool {
        metadata.map { model.isConfiguration(withName: nil, compatibleWithStoreMetadata: $0) } ?? false
    }
    
    private var coordinator: NSPersistentStoreCoordinator {
        NSPersistentStoreCoordinator(managedObjectModel: model)
    }
    
    let storeURL: URL
    let model: NSManagedObjectModel
    
    private let files = FileManager.default
    
    func prepare() throws {
        if hasPending, !isCurrent {
            try restore()
        } else {
            removeAll()
            try makeIfMigrating()
        }
    }
    
    func restore() throws {
        guard hasPending else { return }
        try coordinator.replacePersistentStore(at: storeURL, withPersistentStoreFrom: pendingURL, type: .sqlite)
    }
    
    func removeAll() {
        try? files.removeItem(at: folder)
    }
    
    private func makeIfMigrating() throws {
        guard needsMigration else { return }
        
        do {
            try files.createDirectory(at: partialFolder, withIntermediateDirectories: true)
            try coordinator.replacePersistentStore(
                at: partialFolder.appending(path: storeURL.lastPathComponent),
                withPersistentStoreFrom: storeURL,
                type: .sqlite
            )
            try files.moveItem(at: partialFolder, to: pendingFolder)
        } catch {
            try? files.removeItem(at: partialFolder)
            throw error
        }
    }
}
