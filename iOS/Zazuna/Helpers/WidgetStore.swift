//
//  WidgetStore.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct WidgetStore {
    var folder = AppGroup.folder
    
    private var file: URL? {
        folder?.appending(path: "WidgetSnapshot.json")
    }
    
    func load() -> WidgetSnapshot? {
        file
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode(WidgetSnapshot.self, from: $0) }
    }
    
    func save(_ snapshot: WidgetSnapshot) -> Bool {
        guard
            let file,
            snapshot != load(),
            let data = try? JSONEncoder().encode(snapshot)
        else { return false }
        
        return (try? data.write(to: file, options: .atomic)) != nil
    }
}
