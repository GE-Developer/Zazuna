//
//  DeletionCard.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct DeletionCard: Codable, Sendable, Equatable {
    var type: TargetType
    var rows: [WriteTarget]
    var isBulk = false
    var isNarrowed = false
    var isEvery: Bool?
    var total: Int?
    var balanceBefore: MoneyValue?
    var balanceAfter: MoneyValue?
    var query: SearchQuery?
}
