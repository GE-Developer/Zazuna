//
//  ImportPartRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ImportPartRow: Decodable, Sendable, Equatable {
    var row = -1
    var image = -1
    var date: String
    var name = ""
    var amount: String
    var currency = ""
    var direction: String
    var kind = "other"
    var pending = false
    var category = -1
}
