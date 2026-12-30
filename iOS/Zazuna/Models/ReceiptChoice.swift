//
//  ReceiptChoice.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ReceiptChoice: Decodable, Sendable, Equatable {
    var field: String
    var options: [String]
}
