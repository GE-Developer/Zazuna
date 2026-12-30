//
//  ContextMaps.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ContextMaps: Codable, Sendable, Equatable {
    var categories: [Int: UUID] = [:]
    var payments: [Int: UUID] = [:]
    var plans: [Int: UUID] = [:]
    var goals: [Int: UUID] = [:]
    var debts: [Int: UUID] = [:]
    var assets: [Int: UUID] = [:]
}
