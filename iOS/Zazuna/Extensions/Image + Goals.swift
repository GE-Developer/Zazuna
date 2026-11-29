//
//  Image + Goals.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension SystemImage {
    var goals: Image {
        Image(systemName: "target")
    }
    
    var complete: Image {
        Image(systemName: "checkmark.seal")
    }
    
    var keepSaving: Image {
        Image(systemName: "arrow.up.forward.circle")
    }
    
    var deadline: Image {
        Image(systemName: "flag")
    }
    
    func goal(_ icon: GoalIcon) -> Image {
        switch icon {
        case .star: Image(systemName: "star")
        case .trip: Image(systemName: "airplane")
        case .shield: Image(systemName: "shield")
        case .home: Image(systemName: "house")
        case .car: Image(systemName: "car")
        case .laptop: Image(systemName: "laptopcomputer")
        case .phone: Image(systemName: "iphone")
        case .gift: Image(systemName: "gift")
        case .study: Image(systemName: "graduationcap")
        case .heart: Image(systemName: "heart")
        case .pet: Image(systemName: "pawprint")
        case .bag: Image(systemName: "bag")
        case .target: Image(systemName: "target")
        case .dream: Image(systemName: "sparkles")
        }
    }
    
    func goalMove(_ kind: GoalMoveKind) -> Image {
        switch kind {
        case .deposit: Image(systemName: "plus.circle")
        case .withdrawal: Image(systemName: "minus.circle")
        }
    }
}
