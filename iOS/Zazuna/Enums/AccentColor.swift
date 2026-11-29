//
//  AccentColor.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AccentColor: String, Codable, CaseIterable, Identifiable {
    case hamster
    case green
    case teal
    case blue
    case indigo
    case purple
    case pink
    case red
    
    var id: String { rawValue }
    
    var glow: [GlowTone] {
        switch self {
        case .hamster: [.hamster, .peach, .caramel]
        case .green: [.green, .teal, .blue]
        case .teal: [.teal, .green, .blue]
        case .blue: [.blue, .teal, .indigo]
        case .indigo: [.indigo, .blue, .purple]
        case .purple: [.purple, .indigo, .pink]
        case .pink: [.pink, .purple, .indigo]
        case .red: [.red, .hamster, .pink]
        }
    }
    
    @MainActor
    var title: String {
        switch self {
        case .hamster: L10n("AccentColor.hamster")
        case .green: L10n("AccentColor.green")
        case .teal: L10n("AccentColor.teal")
        case .blue: L10n("AccentColor.blue")
        case .indigo: L10n("AccentColor.indigo")
        case .purple: L10n("AccentColor.purple")
        case .pink: L10n("AccentColor.pink")
        case .red: L10n("AccentColor.red")
        }
    }
    
    init(storedValue: String?) {
        self = Self(rawValue: storedValue ?? "") ?? .hamster
    }
    
    init(from decoder: any Decoder) throws {
        self.init(storedValue: try decoder.singleValueContainer().decode(String.self))
    }
}
