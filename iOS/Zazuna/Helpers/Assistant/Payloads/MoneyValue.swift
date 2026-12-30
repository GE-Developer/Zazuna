//
//  MoneyValue.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct MoneyValue: Sendable, Equatable {
    var amount: Decimal
    var code: String
}

extension MoneyValue: Codable {
    private enum CodingKeys: String, CodingKey {
        case amount
        case code
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard let amount = container.decodeDecimal(forKey: .amount) else {
            throw DecodingError.dataCorruptedError(forKey: .amount, in: container, debugDescription: "amount")
        }
        self.amount = amount
        code = try container.decode(String.self, forKey: .code)
    }
    
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeDecimal(amount, forKey: .amount)
        try container.encode(code, forKey: .code)
    }
}
