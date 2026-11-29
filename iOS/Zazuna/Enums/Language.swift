//
//  Language.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct Language: Identifiable, Hashable {
    let id: String
    let name: String
    let localizedName: String
    
    private static let base = "Base"
    
    init(id: String, current: String) {
        self.id = id
        name = Self.name(of: id, in: id)
        localizedName = Self.name(of: id, in: current)
    }
    
    static func available(in bundle: Bundle, current: String) -> [Language] {
        bundle.localizations
            .filter { $0 != base }
            .map { Language(id: $0, current: current) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    
    static func nativeName(of id: String) -> String {
        name(of: id, in: id)
    }
    
    static func isRightToLeft(_ id: String) -> Bool {
        Locale.Language(identifier: id).characterDirection == .rightToLeft
    }
    
    private static func name(of id: String, in languageID: String) -> String {
        let locale = Locale(identifier: languageID)
        let name = locale.localizedString(forIdentifier: id) ?? id
        return name.capitalizedFirst(with: locale)
    }
}
