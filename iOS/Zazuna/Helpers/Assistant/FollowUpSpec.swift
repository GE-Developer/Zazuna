//
//  FollowUpSpec.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum FollowUpSpec: Equatable, Sendable {
    case group(SearchGrouping)
    case previous
    case preset(SearchPreset)
    case why
    case explain
    case review(month: String)
    
    var posts: Bool {
        switch self {
        case .why, .explain, .review: true
        case .group, .previous, .preset: false
        }
    }
}
