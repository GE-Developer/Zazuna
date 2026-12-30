//
//  AIFileRef.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct AIFileRef: Encodable, Sendable, Equatable {
    let i: Int
    let name: String
    let kind: String
    let pages: Int
}
