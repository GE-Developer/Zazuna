//
//  ReceiptScan.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ReceiptScan: Decodable, Sendable, Equatable {
    var isReceipt: Bool
    var reason: String
    var merchant: String
    var total: String
    var currency: String
    var date: String
    var category: Int
    var unsure: Set<AIField>
    var choices: [ReceiptChoice]
    var isRefund = false
    
    enum CodingKeys: String, CodingKey {
        case kind
        case reason
        case merchant
        case total
        case currency
        case date
        case category
        case unsure
        case choices
        case refund
    }
    
    init(
        isReceipt: Bool = true,
        reason: String = "",
        merchant: String = "",
        total: String = "",
        currency: String = "",
        date: String = "",
        category: Int = -1,
        unsure: Set<AIField> = [],
        choices: [ReceiptChoice] = [],
        isRefund: Bool = false
    ) {
        self.isReceipt = isReceipt
        self.reason = reason
        self.merchant = merchant
        self.total = total
        self.currency = currency
        self.date = date
        self.category = category
        self.unsure = unsure
        self.choices = choices
        self.isRefund = isRefund
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        isReceipt = try container.decode(String.self, forKey: .kind) == "receipt"
        reason = (try? container.decodeIfPresent(String.self, forKey: .reason)) ?? ""
        merchant = (try? container.decodeIfPresent(String.self, forKey: .merchant)) ?? ""
        total = (try? container.decodeIfPresent(String.self, forKey: .total)) ?? ""
        currency = (try? container.decodeIfPresent(String.self, forKey: .currency)) ?? ""
        date = (try? container.decodeIfPresent(String.self, forKey: .date)) ?? ""
        category = (try? container.decodeIfPresent(Int.self, forKey: .category)) ?? -1
        let fields = (try? container.decodeIfPresent([String].self, forKey: .unsure)) ?? []
        unsure = Set(fields.compactMap { AIField(scanKey: $0) })
        choices = (try? container.decodeIfPresent([ReceiptChoice].self, forKey: .choices)) ?? []
        isRefund = (try? container.decodeIfPresent(Bool.self, forKey: .refund)) ?? false
    }
}
