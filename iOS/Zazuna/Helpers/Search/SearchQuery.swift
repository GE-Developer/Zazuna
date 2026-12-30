//
//  SearchQuery.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SearchQuery: Codable, Hashable, Sendable {
    private enum CodingKeys: String, CodingKey {
        case intent
        case kinds
        case categoryIDs
        case paymentIDs
        case words
        case except
        case from
        case to
        case compareFrom
        case compareTo
        case minAmount
        case maxAmount
        case currency
        case toCurrency
        case sort
        case limit
        case skip
        case group
        case preset
    }
    
    var isRanking: Bool {
        sort != nil && group == .none
    }
    
    var hasSubject: Bool {
        !categoryIDs.isEmpty || !paymentIDs.isEmpty || !words.isEmpty
    }
    
    var hasLimits: Bool {
        minAmount != nil || maxAmount != nil
    }
    
    var ranksAmounts: Bool {
        isRanking && (sort == .largest || sort == .smallest)
    }
    
    var intent: SearchIntent
    var kinds: [CategoryKind]
    var categoryIDs: [UUID]
    var paymentIDs: [UUID]
    var words: [String]
    var except: Bool
    var from: String
    var to: String
    var compareFrom: String
    var compareTo: String
    var minAmount: Decimal?
    var maxAmount: Decimal?
    var currency: String
    var toCurrency: String
    var sort: SearchSort?
    var limit: Int
    var skip: Int
    var group: SearchGrouping
    var preset: SearchPreset?
    
    init(
        intent: SearchIntent = .total,
        kinds: [CategoryKind] = [],
        categoryIDs: [UUID] = [],
        paymentIDs: [UUID] = [],
        words: [String] = [],
        except: Bool = false,
        from: String = "",
        to: String = "",
        compareFrom: String = "",
        compareTo: String = "",
        minAmount: Decimal? = nil,
        maxAmount: Decimal? = nil,
        currency: String = "",
        toCurrency: String = "",
        sort: SearchSort? = nil,
        limit: Int = 0,
        skip: Int = 0,
        group: SearchGrouping = .none,
        preset: SearchPreset? = nil
    ) {
        self.intent = intent
        self.kinds = kinds
        self.categoryIDs = categoryIDs
        self.paymentIDs = paymentIDs
        self.words = words
        self.except = except
        self.from = from
        self.to = to
        self.compareFrom = compareFrom
        self.compareTo = compareTo
        self.minAmount = minAmount
        self.maxAmount = maxAmount
        self.currency = currency
        self.toCurrency = toCurrency
        self.sort = sort
        self.limit = limit
        self.skip = skip
        self.group = group
        self.preset = preset
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        intent = (try? container.decodeIfPresent(SearchIntent.self, forKey: .intent)) ?? .total
        kinds = ((try? container.decodeIfPresent([String].self, forKey: .kinds)) ?? []).compactMap { CategoryKind(rawValue: $0) }
        categoryIDs = (try? container.decodeIfPresent([UUID].self, forKey: .categoryIDs)) ?? []
        paymentIDs = (try? container.decodeIfPresent([UUID].self, forKey: .paymentIDs)) ?? []
        words = (try? container.decodeIfPresent([String].self, forKey: .words)) ?? []
        except = (try? container.decodeIfPresent(Bool.self, forKey: .except)) ?? false
        from = (try? container.decodeIfPresent(String.self, forKey: .from)) ?? ""
        to = (try? container.decodeIfPresent(String.self, forKey: .to)) ?? ""
        compareFrom = (try? container.decodeIfPresent(String.self, forKey: .compareFrom)) ?? ""
        compareTo = (try? container.decodeIfPresent(String.self, forKey: .compareTo)) ?? ""
        minAmount = container.decodeDecimal(forKey: .minAmount)
        maxAmount = container.decodeDecimal(forKey: .maxAmount)
        currency = (try? container.decodeIfPresent(String.self, forKey: .currency)) ?? ""
        toCurrency = (try? container.decodeIfPresent(String.self, forKey: .toCurrency)) ?? ""
        sort = try? container.decodeIfPresent(SearchSort.self, forKey: .sort)
        limit = (try? container.decodeIfPresent(Int.self, forKey: .limit)) ?? 0
        skip = (try? container.decodeIfPresent(Int.self, forKey: .skip)) ?? 0
        group = (try? container.decodeIfPresent(SearchGrouping.self, forKey: .group)) ?? .none
        preset = try? container.decodeIfPresent(SearchPreset.self, forKey: .preset)
    }
    
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(intent, forKey: .intent)
        try container.encode(kinds, forKey: .kinds)
        try container.encode(categoryIDs, forKey: .categoryIDs)
        try container.encode(paymentIDs, forKey: .paymentIDs)
        try container.encode(words, forKey: .words)
        try container.encode(except, forKey: .except)
        try container.encode(from, forKey: .from)
        try container.encode(to, forKey: .to)
        try container.encode(compareFrom, forKey: .compareFrom)
        try container.encode(compareTo, forKey: .compareTo)
        try container.encodeDecimal(minAmount, forKey: .minAmount)
        try container.encodeDecimal(maxAmount, forKey: .maxAmount)
        try container.encode(currency, forKey: .currency)
        try container.encode(toCurrency, forKey: .toCurrency)
        try container.encodeIfPresent(sort, forKey: .sort)
        try container.encode(limit, forKey: .limit)
        try container.encode(skip, forKey: .skip)
        try container.encode(group, forKey: .group)
        try container.encodeIfPresent(preset, forKey: .preset)
    }
    
    func page<Item>(of items: [Item], upTo cap: Int) -> [Item] {
        Array(items.dropFirst(skip).prefix(limit > 0 ? min(limit, cap) : cap))
    }
}
