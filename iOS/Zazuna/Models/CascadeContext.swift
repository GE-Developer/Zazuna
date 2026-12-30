//
//  CascadeContext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct CascadeContext: Equatable {
    let clock: CascadeClock
    let key: AnyHashable
    
    static func == (lhs: CascadeContext, rhs: CascadeContext) -> Bool {
        lhs.clock === rhs.clock && lhs.key == rhs.key
    }
}
