//
//  FlowKey.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct FlowKey: Hashable {
    var shareID: String {
        categoryID?.uuidString ?? CostShare.otherID
    }
    
    let kind: CategoryKind
    let categoryID: UUID?
}
