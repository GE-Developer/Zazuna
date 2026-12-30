//
//  ImportPartTotal.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ImportPartTotal: Decodable, Sendable, Equatable {
    var kind: String
    var amount: String
    var currency = ""
    var negative = false
}
