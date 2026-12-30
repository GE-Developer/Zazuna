//
//  Catalog.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

enum Catalog {
    static var bundle: Bundle {
        Bundle(for: Token.self)
    }
    
    static let services = ServiceCatalog(url: bundle.url(forResource: "Services", withExtension: "json"))
    static let languages = Language.available(in: bundle, current: "en").map(\.id)
    
    static func values() throws -> [String] {
        let files = languages.flatMap { language in
            ["strings", "stringsdict"].compactMap { bundle.url(forResource: "Localizable", withExtension: $0, subdirectory: nil, localization: language) }
        }
        
        return try files.flatMap { try texts(in: PropertyListSerialization.propertyList(from: Data(contentsOf: $0), format: nil)) }
    }
    
    private static func texts(in value: Any) -> [String] {
        switch value {
        case let text as String: [text]
        case let table as [String: Any]: table.values.flatMap { texts(in: $0) }
        default: []
        }
    }
}

private final class Token {}
