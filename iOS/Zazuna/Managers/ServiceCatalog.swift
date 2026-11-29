//
//  ServiceCatalog.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ServiceCatalog {
    let services: [ServicePreset]
    static let shared = ServiceCatalog()
    
    init(url: URL? = Bundle.main.url(forResource: "Services", withExtension: "json")) {
        services = url
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode([ServicePreset].self, from: $0) } ?? []
    }
    
    func service(named name: String) -> ServicePreset? {
        services.first { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }
    }
}
