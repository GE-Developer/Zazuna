//
//  BulkEditor.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct BulkEditor {
    private let spends = SpendStore.shared
    private let incomes = SpendStore.incomes
    private let payments = PaymentStore.shared
    private let categories = CategoryStore.shared
    
    func canApply(_ proposal: DraftPayload) -> Bool {
        proposal.categoryID.map { categories.category(id: $0)?.kind == proposal.type.categoryKind } ?? true
    }
    
    func states(of refs: [TargetRef], for proposal: DraftPayload) -> [CardRowState] {
        let ids = refs.map { AssistantSelector.itemID(of: $0) }
        let isSettled = settled(ids.compactMap(\.self), by: proposal)
        return ids.map { id in id.flatMap { isSettled[$0] }.map { $0 ? .already : .ready } ?? .gone }
    }
    
    func apply(_ proposal: DraftPayload, to refs: [TargetRef]) async throws {
        let ids = refs.compactMap { AssistantSelector.itemID(of: $0) }
        
        switch proposal.type {
        case .spend: try await spends.update(ids: ids) { proposal.applied(to: $0) }
        case .income: try await incomes.update(ids: ids) { proposal.applied(to: $0) }
        case .subscription, .bill: try await payments.update(ids: ids) { proposal.applied(to: $0) }
        default: break
        }
    }
    
    private func settled(_ ids: [UUID], by proposal: DraftPayload) -> [UUID: Bool] {
        let pairs = switch proposal.type {
        case .spend: spends.spends(ids: ids).map { ($0.id, proposal.isSettled(on: $0)) }
        case .income: incomes.spends(ids: ids).map { ($0.id, proposal.isSettled(on: $0)) }
        case .subscription, .bill: payments.payments(ids: ids).map { ($0.id, proposal.isSettled(on: $0)) }
        default: [(UUID, Bool)]()
        }
        return Dictionary(pairs) { first, _ in first }
    }
}
