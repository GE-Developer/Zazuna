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
    case balance
    case chat
    case chatMessage
    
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
        case .balance: "BalanceEntity"
        case .chat: "AssistantChatEntity"
        case .chatMessage: "AssistantMessageEntity"
        }
    }
    
    var isRecord: Bool {
        switch self {
        case .chat, .chatMessage: false
        default: true
        }
    }
    
    var stream: SyncStream {
        isRecord ? .records : .chats
    }
    
    var units: [String: [String]] {
        Self.unitsByEntity[self] ?? [:]
    }
    
    var daySets: Set<String> {
        self == .incomePlan ? ["skippedDays"] : []
    }
    
    var rank: Int {
        Self.ranks[self] ?? 0
    }
    
    private var declaredUnits: [String: [String]] {
        switch self {
        case .category, .chat, .chatMessage: [:]
        case .incomePlan: ["money": ["amount", "currencyCode", "goalSplits"]]
        case .goal: ["target": ["target", "currencyCode"]]
        case .asset, .debt, .payment, .paymentCharge, .debtPayment, .balance: ["money": ["amount", "currencyCode"]]
        case .spend: ["money": ["amount", "currencyCode", "baseAmount", "baseCode"], "planned": ["plan", "planDay", "planAmount"]]
        case .goalMove: ["money": ["amount", "currencyCode", "goalAmount", "goalCode"]]
        case .assetEntry: ["money": ["amount", "currencyCode", "assetAmount", "assetCode"]]
        }
    }
    
    private static let unitsByEntity = Dictionary(uniqueKeysWithValues: allCases.map { ($0, $0.declaredUnits) })
    private static let ranks = Dictionary(uniqueKeysWithValues: allCases.enumerated().map { ($0.element, $0.offset) })
    private static let byEntityName = Dictionary(uniqueKeysWithValues: allCases.map { ($0.entityName, $0) })
    
    init?(entityName: String) {
        guard let entity = Self.byEntityName[entityName] else { return nil }
        self = entity
    }
}
