//
//  AIStatement.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct AIStatement: Codable, Sendable, Equatable {
    var holder: [String] = []
    var accounts: [String] = []
    var currency = ""
    var from = ""
    var to = ""
    var dateOrder = ""
    
    enum CodingKeys: String, CodingKey {
        case holder
        case accounts
        case currency
        case from
        case to
        case dateOrder = "date_order"
    }
}
