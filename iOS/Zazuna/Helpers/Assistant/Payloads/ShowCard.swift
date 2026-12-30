//
//  ShowCard.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ShowCard: Sendable, Equatable {
    var edition = 0
    var type: ShowType
    var target: TargetRef?
    var query = ShowQuery()
    var day: String
    var figures: [CardFigure] = []
    var items: [TargetRef] = []
    var isBalanceOff = false
    
    func money(_ key: CardFigureKey) -> MoneyValue? {
        figures.lazy.compactMap { figure -> MoneyValue? in
            guard figure.key == key, case .money(let money) = figure.value else { return nil }
            return money
        }.first
    }
    
    func day(of key: CardFigureKey) -> String? {
        figures.lazy.compactMap { figure -> String? in
            guard figure.key == key, case .day(let day) = figure.value else { return nil }
            return day
        }.first
    }
}

extension ShowCard: Codable {
    private enum CodingKeys: String, CodingKey {
        case edition
        case type
        case target
        case query
        case day
        case figures
        case items
        case isBalanceOff
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        edition = try container.decodeIfPresent(Int.self, forKey: .edition) ?? 0
        type = try container.decode(ShowType.self, forKey: .type)
        target = try container.decodeIfPresent(TargetRef.self, forKey: .target)
        query = try container.decodeIfPresent(ShowQuery.self, forKey: .query) ?? ShowQuery()
        day = try container.decodeIfPresent(String.self, forKey: .day) ?? ""
        figures = try container.decodeIfPresent([CardFigure].self, forKey: .figures) ?? []
        items = try container.decodeIfPresent([TargetRef].self, forKey: .items) ?? []
        isBalanceOff = try container.decodeIfPresent(Bool.self, forKey: .isBalanceOff) ?? false
    }
}
