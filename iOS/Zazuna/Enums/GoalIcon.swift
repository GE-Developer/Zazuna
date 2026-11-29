//
//  GoalIcon.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum GoalIcon: String, CaseIterable, Identifiable {
    case star
    case trip
    case shield
    case home
    case car
    case laptop
    case phone
    case gift
    case study
    case heart
    case pet
    case bag
    case target
    case dream
    
    var id: String { rawValue }
    
    @MainActor
    var title: String {
        switch self {
        case .star: L10n("GoalIcon.star")
        case .trip: L10n("GoalIcon.trip")
        case .shield: L10n("GoalIcon.shield")
        case .home: L10n("GoalIcon.home")
        case .car: L10n("GoalIcon.car")
        case .laptop: L10n("GoalIcon.laptop")
        case .phone: L10n("GoalIcon.phone")
        case .gift: L10n("GoalIcon.gift")
        case .study: L10n("GoalIcon.study")
        case .heart: L10n("GoalIcon.heart")
        case .pet: L10n("GoalIcon.pet")
        case .bag: L10n("GoalIcon.bag")
        case .target: L10n("GoalIcon.target")
        case .dream: L10n("GoalIcon.dream")
        }
    }
}
