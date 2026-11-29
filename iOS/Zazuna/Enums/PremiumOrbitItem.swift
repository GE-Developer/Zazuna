//
//  PremiumOrbitItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum PremiumOrbitItem: Int, CaseIterable, Identifiable {
    case movies
    case home
    case music
    case electricity
    case games
    case internet
    case car
    case cloud
    
    var id: Int { rawValue }
}
