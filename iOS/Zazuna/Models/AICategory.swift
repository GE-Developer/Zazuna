//
//  AICategory.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct AICategory: Encodable, Sendable, Equatable {
    let i: Int
    let name: String
    let kind: String?
    
    init(i: Int, name: String, kind: String? = nil) {
        self.i = i
        self.name = name
        self.kind = kind
    }
}
