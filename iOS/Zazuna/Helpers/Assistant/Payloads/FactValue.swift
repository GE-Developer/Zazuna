//
//  FactValue.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum FactValue: Codable, Sendable, Equatable {
    case money(MoneyValue)
    case count(Int)
    case percent(Int)
    case ratio(Decimal)
    case day(String)
    case period(from: String, to: String)
    case month(String)
    case text(String)
    
    var isDate: Bool {
        switch self {
        case .day, .period, .month: true
        case .money, .count, .percent, .ratio, .text: false
        }
    }
    
    private enum CodingKeys: String, CodingKey {
        case money
        case count
        case percent
        case ratio
        case day
        case period
        case month
        case text
    }
    
    private enum PeriodKeys: String, CodingKey {
        case from
        case to
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch container.allKeys.first {
        case .money:
            self = .money(try container.decode(MoneyValue.self, forKey: .money))
        case .count:
            self = .count(try container.decode(Int.self, forKey: .count))
        case .percent:
            self = .percent(try container.decode(Int.self, forKey: .percent))
        case .ratio:
            guard let ratio = container.decodeDecimal(forKey: .ratio) else {
                throw DecodingError.dataCorruptedError(forKey: .ratio, in: container, debugDescription: "ratio")
            }
            self = .ratio(ratio)
        case .day:
            self = .day(try container.decode(String.self, forKey: .day))
        case .period:
            let period = try container.nestedContainer(keyedBy: PeriodKeys.self, forKey: .period)
            self = .period(from: try period.decode(String.self, forKey: .from), to: try period.decode(String.self, forKey: .to))
        case .month:
            self = .month(try container.decode(String.self, forKey: .month))
        case .text:
            self = .text(try container.decode(String.self, forKey: .text))
        case nil:
            throw DecodingError.dataCorrupted(DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "fact"))
        }
    }
    
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .money(let money):
            try container.encode(money, forKey: .money)
        case .count(let count):
            try container.encode(count, forKey: .count)
        case .percent(let percent):
            try container.encode(percent, forKey: .percent)
        case .ratio(let ratio):
            try container.encodeDecimal(ratio, forKey: .ratio)
        case .day(let day):
            try container.encode(day, forKey: .day)
        case .period(let from, let to):
            var period = container.nestedContainer(keyedBy: PeriodKeys.self, forKey: .period)
            try period.encode(from, forKey: .from)
            try period.encode(to, forKey: .to)
        case .month(let month):
            try container.encode(month, forKey: .month)
        case .text(let text):
            try container.encode(text, forKey: .text)
        }
    }
}
