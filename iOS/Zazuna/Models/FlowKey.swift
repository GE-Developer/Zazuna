//
//  FlowKey.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct FlowKey: Hashable {
    let kind: CategoryKind
    let categoryID: UUID?
    
    var shareID: String {
        categoryID?.uuidString ?? CostShare.otherID
    }
}
