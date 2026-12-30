//
//  RecordWords.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum RecordWords {
    private static let nameLength = 60
    
    static func text(of ref: TargetRef, snapshot: AssistantSnapshot) -> String? {
        switch ref {
        case .charge(let id, let day):
            return snapshot.payments.first { $0.id == id }.map { line([name($0.name), day]) }
        case .expected(let id, let day):
            return snapshot.plans.first { $0.id == id }.map { line([name($0.name), day]) }
        case .balanceRecord(let id):
            return snapshot.balanceRecords.first { $0.id == id }.map { line([money($0.amount, $0.currencyCode), snapshot.calendar.dayString(from: $0.day)]) }
        case .category(let id):
            return snapshot.categoryNames[id].map { name($0) }
        case .spend, .income, .payment, .plan, .goal, .goalMove, .debt, .repayment, .asset, .ledgerEntry:
            return DraftCodec.payload(of: ref, snapshot: snapshot).map { text(of: $0, snapshot: snapshot) }
        }
    }
    
    static func text(of draft: DraftPayload, snapshot: AssistantSnapshot) -> String {
        line([
            name(of: draft, snapshot: snapshot),
            draft.amount.map { money($0, draft.currency) } ?? "",
            draft.day,
            draft.direction?.rawValue ?? "",
            draft.cycle?.rawValue ?? "",
            draft.endDay.isEmpty ? "" : "until \(draft.endDay)",
            draft.deadline.isEmpty ? "" : "by \(draft.deadline)",
            draft.dueDay.isEmpty ? "" : "due \(draft.dueDay)",
            draft.saved.map { "already \(money($0, draft.currency))" } ?? ""
        ])
    }
    
    static func title(of ref: TargetRef, snapshot: AssistantSnapshot) -> String? {
        switch ref {
        case .charge(let id, _):
            return snapshot.payments.first { $0.id == id }?.name
        case .expected(let id, _):
            return snapshot.plans.first { $0.id == id }?.name
        case .category(let id):
            return snapshot.categoryNames[id]
        case .balanceRecord:
            return nil
        case .spend, .income, .payment, .plan, .goal, .goalMove, .debt, .repayment, .asset, .ledgerEntry:
            return DraftCodec.payload(of: ref, snapshot: snapshot).flatMap { draft in
                draft.title.nonEmpty ?? parent(of: draft, snapshot: snapshot) ?? draft.categoryID.flatMap { snapshot.categoryNames[$0] }
            }
        }
    }
    
    static func name(of draft: DraftPayload, snapshot: AssistantSnapshot) -> String {
        name(draft.title.nonEmpty ?? parent(of: draft, snapshot: snapshot) ?? "")
    }
    
    static func name(_ text: String) -> String {
        AIText.clean(text, limit: nameLength)
    }
    
    static func money(_ amount: Decimal, _ code: String) -> String {
        line(["\(amount)", code])
    }
    
    private static func parent(of draft: DraftPayload, snapshot: AssistantSnapshot) -> String? {
        if let id = draft.goalID {
            return snapshot.goals.first { $0.id == id }?.name
        }
        if let id = draft.debtID {
            return snapshot.debts.first { $0.id == id }?.name
        }
        return draft.assetID.flatMap { id in snapshot.assets.first { $0.id == id }?.name }
    }
    
    private static func line(_ parts: [String]) -> String {
        parts.filter { !$0.isEmpty }.joined(separator: " ")
    }
}
