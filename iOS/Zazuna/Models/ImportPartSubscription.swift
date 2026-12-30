//
//  ImportPartSubscription.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ImportPartSubscription: Decodable, Sendable, Equatable {
    var name: String
    var amount = ""
    var currency = ""
    var cycle = ""
    var nextDate = ""
    var active = true
    var category = -1
    
    enum CodingKeys: String, CodingKey {
        case name
        case amount
        case currency
        case cycle
        case nextDate = "next_date"
        case active
        case category
    }
}
