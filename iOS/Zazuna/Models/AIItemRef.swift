//
//  AIItemRef.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct AIItemRef: Encodable, Sendable, Equatable {
    var kind: String?
    var state: String?
    var category: String?
    
    let i: Int
    let name: String
    
    init(i: Int, name: String, kind: String? = nil, state: String? = nil, category: String? = nil) {
        self.i = i
        self.name = name
        self.kind = kind
        self.state = state
        self.category = category
    }
}
