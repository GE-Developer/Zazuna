//
//  ImportPartAnswer.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ImportPartAnswer: Decodable, Sendable, Equatable {
    var transactions: [ImportPartRow] = []
    var subscriptions: [ImportPartSubscription] = []
    var skipped: [ImportPartSkip] = []
    var totals: [ImportPartTotal] = []
    var dropped = 0
    
    enum CodingKeys: String, CodingKey {
        case transactions
        case subscriptions
        case skipped
        case totals
        case dropped
    }
    
    init(transactions: [ImportPartRow] = [], subscriptions: [ImportPartSubscription] = [], skipped: [ImportPartSkip] = [], totals: [ImportPartTotal] = [], dropped: Int = 0) {
        self.transactions = transactions
        self.subscriptions = subscriptions
        self.skipped = skipped
        self.totals = totals
        self.dropped = dropped
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rows = (try? container.decode([Lossy<ImportPartRow>].self, forKey: .transactions)) ?? []
        transactions = rows.compactMap(\.value)
        subscriptions = ((try? container.decode([Lossy<ImportPartSubscription>].self, forKey: .subscriptions)) ?? []).compactMap(\.value)
        skipped = ((try? container.decode([Lossy<ImportPartSkip>].self, forKey: .skipped)) ?? []).compactMap(\.value)
        totals = ((try? container.decode([Lossy<ImportPartTotal>].self, forKey: .totals)) ?? []).compactMap(\.value)
        dropped = max((try? container.decodeIfPresent(Int.self, forKey: .dropped)) ?? 0, 0) + rows.count - transactions.count
    }
}
