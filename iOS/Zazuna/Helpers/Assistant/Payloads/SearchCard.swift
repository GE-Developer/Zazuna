//
//  SearchCard.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SearchCard: Sendable, Equatable {
    var edition = 0
    var query: SearchQuery
    var day: String
    var baseCode: String
    var isIncome = false
    var total: Decimal = 0
    var count = 0
    var recordCount = 0
    var income: Decimal?
    var converted: MoneyValue?
    var comparison: SearchComparison?
    var groups: [SearchGroupLine] = []
    var groupCount = 0
    var records: [TargetRef] = []
    var top: [SearchTopRow] = []
    var missingRates = 0
}

extension SearchCard: Codable {
    private enum CodingKeys: String, CodingKey {
        case edition
        case query
        case day
        case baseCode
        case isIncome
        case total
        case count
        case recordCount
        case income
        case converted
        case comparison
        case groups
        case groupCount
        case records
        case top
        case missingRates
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        edition = try container.decodeIfPresent(Int.self, forKey: .edition) ?? 0
        query = try container.decodeIfPresent(SearchQuery.self, forKey: .query) ?? SearchQuery()
        day = try container.decodeIfPresent(String.self, forKey: .day) ?? ""
        baseCode = try container.decodeIfPresent(String.self, forKey: .baseCode) ?? ""
        isIncome = try container.decodeIfPresent(Bool.self, forKey: .isIncome) ?? false
        total = container.decodeDecimal(forKey: .total) ?? 0
        count = try container.decodeIfPresent(Int.self, forKey: .count) ?? 0
        recordCount = try container.decodeIfPresent(Int.self, forKey: .recordCount) ?? count
        income = container.decodeDecimal(forKey: .income)
        converted = try container.decodeIfPresent(MoneyValue.self, forKey: .converted)
        comparison = try container.decodeIfPresent(SearchComparison.self, forKey: .comparison)
        groups = try container.decodeIfPresent([SearchGroupLine].self, forKey: .groups) ?? []
        groupCount = try container.decodeIfPresent(Int.self, forKey: .groupCount) ?? groups.count
        records = try container.decodeIfPresent([TargetRef].self, forKey: .records) ?? []
        top = try container.decodeIfPresent([SearchTopRow].self, forKey: .top) ?? []
        missingRates = try container.decodeIfPresent(Int.self, forKey: .missingRates) ?? 0
    }
    
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(edition, forKey: .edition)
        try container.encode(query, forKey: .query)
        try container.encode(day, forKey: .day)
        try container.encode(baseCode, forKey: .baseCode)
        try container.encode(isIncome, forKey: .isIncome)
        try container.encodeDecimal(total, forKey: .total)
        try container.encode(count, forKey: .count)
        try container.encode(recordCount, forKey: .recordCount)
        try container.encodeDecimal(income, forKey: .income)
        try container.encodeIfPresent(converted, forKey: .converted)
        try container.encodeIfPresent(comparison, forKey: .comparison)
        try container.encode(groups, forKey: .groups)
        try container.encode(groupCount, forKey: .groupCount)
        try container.encode(records, forKey: .records)
        try container.encode(top, forKey: .top)
        try container.encode(missingRates, forKey: .missingRates)
    }
}
