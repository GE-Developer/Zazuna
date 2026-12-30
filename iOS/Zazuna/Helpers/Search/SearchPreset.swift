//
//  SearchPreset.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum SearchPreset: String, CaseIterable, Codable, Sendable {
    case thisMonth
    case lastMonth
    case lastThreeMonths
    case thisYear
    case allTime
}
