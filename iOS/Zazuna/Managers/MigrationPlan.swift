//
//  MigrationPlan.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData

struct MigrationPlan {
    var isValid: Bool {
        guard
            let info = NSDictionary(contentsOf: modelURL.appending(path: "VersionInfo.plist")),
            let checksums = info["NSManagedObjectModel_VersionChecksums"] as? [String: String],
            info["NSManagedObjectModel_CurrentVersionName"] as? String == ModelVersion.current.name
        else { return false }
        
        let planned = Dictionary(uniqueKeysWithValues: ModelVersion.allCases.map { ($0.name, $0.checksum) })
        return checksums == planned && Set(planned.values).count == planned.count
    }
    
    let modelURL: URL
    
    func manager() -> NSStagedMigrationManager? {
        let versions = ModelVersion.allCases
        guard versions.count > 1 else { return nil }
        return NSStagedMigrationManager(zip(versions, versions.dropFirst()).map { stage(from: $0, to: $1) })
    }
    
    func url(of version: ModelVersion) -> URL {
        modelURL.appending(path: "\(version.name).mom")
    }
    
    private func reference(_ version: ModelVersion) -> NSManagedObjectModelReference {
        NSManagedObjectModelReference(fileURL: url(of: version), versionChecksum: version.checksum)
    }
    
    private func stage(from current: ModelVersion, to next: ModelVersion) -> NSCustomMigrationStage {
        let stage = NSCustomMigrationStage(migratingFrom: reference(current), to: reference(next))
        stage.label = "\(current.rawValue)-\(next.rawValue)"
        return stage
    }
}
