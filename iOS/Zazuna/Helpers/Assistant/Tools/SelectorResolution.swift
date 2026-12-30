//
//  SelectorResolution.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum SelectorResolution: Equatable, Sendable {
    case none
    case one(TargetRef)
    case many([TargetRef], total: Int)
    
    var refs: [TargetRef] {
        switch self {
        case .none: []
        case .one(let ref): [ref]
        case .many(let refs, _): refs
        }
    }
    
    var total: Int {
        if case .many(_, let total) = self { return total }
        return refs.count
    }
    
    var isNarrowed: Bool {
        total > refs.count
    }
}
