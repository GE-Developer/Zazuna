//
//  Image + Goals.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension SystemImage {
    var goals: Image {
        target
    }
    
    var complete: Image {
        seal
    }
    
    var keepSaving: Image {
        Image(systemName: "arrow.up.forward.circle")
    }
    
    var deadline: Image {
        flag
    }
    
    func goal(_ icon: GoalIcon) -> Image {
        switch icon {
        case .star: star
        case .trip: Image(systemName: "airplane")
        case .shield: shield
        case .home: house
        case .car: car
        case .laptop: laptop
        case .phone: mobile
        case .gift: gift
        case .study: graduationCap
        case .heart: Image(systemName: "heart")
        case .pet: Image(systemName: "pawprint")
        case .bag: bag
        case .target: target
        case .dream: sparkles
        }
    }
    
    func goalMove(_ kind: GoalMoveKind) -> Image {
        switch kind {
        case .deposit: plusCircle
        case .withdrawal: minusCircle
        }
    }
}
