//
//  SyncEntity.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum SyncEntity: String, CaseIterable, Sendable {
    case category
    case incomePlan
    case goal
    case asset
    case debt
    case payment
    case paymentCharge
    case spend
    case goalMove
    case assetEntry
    case debtPayment
    
    var entityName: String {
        switch self {
        case .category: "CategoryEntity"
        case .incomePlan: "IncomePlanEntity"
        case .goal: "GoalEntity"
        case .asset: "AssetEntity"
        case .debt: "DebtEntity"
        case .payment: "PaymentEntity"
        case .paymentCharge: "PaymentChargeEntity"
        case .spend: "SpendEntity"
        case .goalMove: "GoalMoveEntity"
        case .assetEntry: "AssetEntryEntity"
        case .debtPayment: "DebtPaymentEntity"
        }
    }
    
    var units: [String: [String]] {
        switch self {
        case .category: [:]
        case .incomePlan: ["money": ["amount", "currencyCode", "goalSplits"]]
        case .goal: ["target": ["target", "currencyCode"]]
        case .asset, .debt, .payment, .paymentCharge, .debtPayment: ["money": ["amount", "currencyCode"]]
        case .spend: ["money": ["amount", "currencyCode", "baseAmount", "baseCode"], "planned": ["plan", "planDay", "planAmount"]]
        case .goalMove: ["money": ["amount", "currencyCode", "goalAmount", "goalCode"]]
        case .assetEntry: ["money": ["amount", "currencyCode", "assetAmount", "assetCode"]]
        }
    }
    
    var daySets: Set<String> {
        self == .incomePlan ? ["skippedDays"] : []
    }
    
    var rank: Int {
        Self.allCases.firstIndex(of: self) ?? 0
    }
    
    init?(entityName: String) {
        guard let entity = Self.allCases.first(where: { $0.entityName == entityName }) else { return nil }
        self = entity
    }
}
