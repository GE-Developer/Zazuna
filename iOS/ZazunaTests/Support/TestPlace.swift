//
//  TestPlace.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

enum TestPlace {
    static let root = prepare()
    
    private static let prefix = "ZazunaTests"
    
    static func folder() throws -> URL {
        let folder = root.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }
    
    static func storeURL() throws -> URL {
        try folder().appending(path: "Store.sqlite")
    }
    
    static func defaults() -> UserDefaults {
        suite().defaults
    }
    
    static func suite() -> (name: String, defaults: UserDefaults) {
        let name = [prefix, root.lastPathComponent, UUID().uuidString].joined(separator: ".")
        return (name, UserDefaults(suiteName: name)!)
    }
    
    private static func prepare() -> URL {
        let manager = FileManager.default
        let base = manager.temporaryDirectory.appending(path: prefix)
        let preferences = URL.libraryDirectory.appending(path: "Preferences")
        
        for name in contents(of: base) where isGone(name) {
            try? manager.removeItem(at: base.appending(path: name))
        }
        
        for file in contents(of: preferences) {
            let parts = file.split(separator: ".")
            guard parts.count == 4, parts[0] == prefix, parts[3] == "plist", isGone(parts[1]) else { continue }
            
            try? manager.removeItem(at: preferences.appending(path: file))
        }
        
        let root = base.appending(path: String(getpid()))
        try? manager.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }
    
    private static func contents(of folder: URL) -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))) ?? []
    }
    
    private static func isGone(_ id: some StringProtocol) -> Bool {
        guard let pid = pid_t(id), pid > 0 else { return false }
        
        return kill(pid, 0) == -1 && errno == ESRCH
    }
}
