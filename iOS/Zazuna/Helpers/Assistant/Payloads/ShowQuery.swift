//
//  ShowQuery.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ShowQuery: Sendable, Equatable {
    var kinds: [CategoryKind] = []
    var from = ""
    var to = ""
    var date = ""
    var days = 0
    var amount: MoneyValue?
    var toCurrency = ""
    var sort: SearchSort?
    var limit = 0
    var minAmount: MoneyValue?
    var maxAmount: MoneyValue?
    var mode: CostMode?
    var period: CostPeriod?
    var debtKind: DebtKind?
}

extension ShowQuery: Codable {
    private enum CodingKeys: String, CodingKey {
        case kinds
        case from
        case to
        case date
        case days
        case amount
        case toCurrency
        case sort
        case limit
        case minAmount
        case maxAmount
        case mode
        case period
        case debtKind
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        kinds = try container.decodeIfPresent([CategoryKind].self, forKey: .kinds) ?? []
        from = try container.decodeIfPresent(String.self, forKey: .from) ?? ""
        to = try container.decodeIfPresent(String.self, forKey: .to) ?? ""
        date = try container.decodeIfPresent(String.self, forKey: .date) ?? ""
        days = try container.decodeIfPresent(Int.self, forKey: .days) ?? 0
        amount = try container.decodeIfPresent(MoneyValue.self, forKey: .amount)
        toCurrency = try container.decodeIfPresent(String.self, forKey: .toCurrency) ?? ""
        sort = try container.decodeIfPresent(SearchSort.self, forKey: .sort)
        limit = try container.decodeIfPresent(Int.self, forKey: .limit) ?? 0
        minAmount = try container.decodeIfPresent(MoneyValue.self, forKey: .minAmount)
        maxAmount = try container.decodeIfPresent(MoneyValue.self, forKey: .maxAmount)
        mode = try container.decodeIfPresent(CostMode.self, forKey: .mode)
        period = try container.decodeIfPresent(CostPeriod.self, forKey: .period)
        debtKind = try container.decodeIfPresent(DebtKind.self, forKey: .debtKind)
    }
}
