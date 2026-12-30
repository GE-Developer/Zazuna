//
//  DraftDecorator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct DraftDecorator: Sendable {
    let snapshot: AssistantSnapshot
    let catalog: ServiceCatalog
    
    init(snapshot: AssistantSnapshot, catalog: ServiceCatalog = .shared) {
        self.snapshot = snapshot
        self.catalog = catalog
    }
    
    static func isSame(_ first: String, _ second: String) -> Bool {
        let first = first.trimmingCharacters(in: .whitespacesAndNewlines)
        let second = second.trimmingCharacters(in: .whitespacesAndNewlines)
        return !first.isEmpty && first.compare(second, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
    }
    
    static func preset(_ payment: Payment, lists: AssistantLists, catalog: ServiceCatalog = .shared) -> Payment {
        guard let service = catalog.service(named: payment.name, for: payment.kind) else { return payment }
        
        var payment = payment
        payment.apply(service)
        if payment.categoryID == nil, let category = lists.categories.first(where: { $0.preset == service.category }), category.kind == CategoryKind(payment.kind) {
            payment.categoryID = category.id
        }
        return payment
    }
    
    func decorated(_ item: DraftItem) -> DraftItem {
        var item = item
        switch item.record {
        case .payment(let payment):
            let shown = Self.preset(payment, lists: snapshot.lists, catalog: catalog)
            item.record = .payment(shown)
            item.duplicate = snapshot.payments.first { !$0.isArchived && $0.kind == shown.kind && isSameName($0.name, shown) }?.name
        case .incomePlan(let plan):
            item.duplicate = snapshot.plans.first { !$0.isArchived && Self.isSame($0.name, plan.name) }?.name
        case .goal(let goal, _):
            item.duplicate = snapshot.goals.first { !$0.isCompleted && Self.isSame($0.name, goal.name) }?.name
        case .debt(let debt, _):
            item.duplicate = snapshot.openDebts(of: debt.kind).first { Self.isSame($0.name, debt.name) }?.name
        case .asset(let asset):
            item.duplicate = snapshot.assets.first { Self.isSame($0.name, asset.name) }?.name
        case .spend(let spend):
            item.duplicate = twin(of: spend)
        case .goalMove, .repayment, .ledgerEntry, .category:
            break
        }
        return item
    }
    
    private func isSameName(_ name: String, _ payment: Payment) -> Bool {
        Self.isSame(name, payment.name) || catalog.isSame(name, payment.name, for: payment.kind)
    }
    
    private func twin(of spend: Spend) -> String? {
        guard spend.amount > 0 else { return nil }
        
        let records = spend.kind == .income ? snapshot.incomes : snapshot.spends
        if let record = records.first(where: { $0.id != spend.id && isTwin(amount: $0.amount, code: $0.currencyCode, day: $0.day, categoryID: $0.categoryID, note: $0.note, of: spend) }) {
            return record.note
        }
        
        let type: DraftType = spend.kind == .income ? .income : .spend
        return snapshot.chatDrafts.first { draft in
            guard draft.type == type, !draft.done, let amount = draft.amount, let day = snapshot.calendar.date(fromDay: draft.day) else { return false }
            return isTwin(amount: amount, code: draft.currency, day: day, categoryID: draft.categoryID, note: draft.title, of: spend)
        }?.title
    }
    
    private func isTwin(amount: Decimal, code: String, day: Date, categoryID: UUID?, note: String, of spend: Spend) -> Bool {
        guard amount == spend.amount, code == spend.currencyCode else { return false }
        
        let distance = snapshot.calendar.dateComponents([.day], from: snapshot.calendar.startOfDay(for: day), to: snapshot.calendar.startOfDay(for: spend.day)).day ?? Int.max
        let isSameCategory = categoryID != nil && categoryID == spend.categoryID
        return abs(distance) <= 1 && (isSameCategory || Self.isSame(note, spend.note))
    }
}
