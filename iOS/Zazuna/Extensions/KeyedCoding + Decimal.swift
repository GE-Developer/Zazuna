//
//  KeyedCoding + Decimal.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension KeyedEncodingContainer {
    mutating func encodeDecimal(_ value: Decimal?, forKey key: Key) throws {
        try encodeIfPresent(value?.description, forKey: key)
    }
}

extension KeyedDecodingContainer {
    func decodeDecimal(forKey key: Key) -> Decimal? {
        (try? decodeIfPresent(String.self, forKey: key)).flatMap { Decimal(string: $0, locale: .posix) }
    }
}
