//
//  ReceiptFill.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ReceiptFill: Sendable, Equatable {
    var amount: Decimal?
    var currencyCode: String?
    var day: Date?
    var categoryID: UUID?
    var note: String?
    var marks: Set<AIField> = []
    var currencyOptions: [String] = []
    var dateOptions: [Date] = []
}
