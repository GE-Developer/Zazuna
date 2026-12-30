//
//  AddTool.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AddTool: AssistantTool {
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        let records = op.records.map { withoutDebt($0, maps: maps, snapshot: snapshot) }
        if op.replace, let output = corrected(records, maps: maps, snapshot: snapshot) {
            return output
        }
        
        let filled = DraftFiller(snapshot: snapshot, maps: maps).items(from: records)
        let drafts = filled.items.map { draft(from: $0, snapshot: snapshot) }
        let repayments = filled.dropped.filter { $0.type == .repayment }
        guard !drafts.isEmpty || !repayments.isEmpty else { return ToolOutput(leftOut: filled.dropped.count) }
        
        var output = repayments.isEmpty ? ToolOutput() : debts(for: repayments, maps: maps, snapshot: snapshot)
        output.leftOut = filled.dropped.count - repayments.count
        if !drafts.isEmpty {
            output.cards.insert(.drafts(DraftsCard(drafts: drafts)), at: 0)
            output.isEmpty = false
        }
        return output
    }
    
    private func draft(from item: DraftItem, snapshot: AssistantSnapshot) -> DraftPayload {
        DraftCodec.payload(DraftDecorator(snapshot: snapshot).decorated(item), calendar: snapshot.calendar)
    }
    
    // MARK: - Repayments
    
    private func withoutDebt(_ record: DraftFields, maps: ContextMaps, snapshot: AssistantSnapshot) -> DraftFields {
        guard
            record.type == .repayment,
            maps.debts[record.debt] == nil,
            let kind = DebtKind(rawValue: record.direction),
            snapshot.openDebts(of: kind).isEmpty,
            AIValueParser(calendar: snapshot.calendar).amount(from: record.amount) != nil
        else { return record }
        
        return DraftFields(
            type: kind == .lent ? .income : .spend,
            title: record.title.nonEmpty ?? record.note,
            amount: record.amount,
            currency: record.currency,
            date: record.date,
            unsure: record.unsure
        )
    }
    
    private func debts(for repayments: [DraftFields], maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        let sides = Set(repayments.map { DebtKind(rawValue: $0.direction) })
        let direction = sides.count == 1 ? sides.first?.map { MoveDirection($0) } : nil
        return ShowDebts().run(AssistantOp(kind: .show, type: ShowType.debts.rawValue, direction: direction), maps: maps, snapshot: snapshot)
    }
    
    // MARK: - Corrections
    
    private func corrected(_ records: [DraftFields], maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput? {
        let filler = DraftFiller(snapshot: snapshot, maps: maps)
        guard records.count == 1, let asked = filler.item(from: records[0]), let (card, old) = match(of: asked, snapshot: snapshot) else { return nil }
        
        let current = known(old, snapshot: snapshot)
        guard let item = filler.item(from: whole(records[0], from: current)) else { return nil }
        
        guard !isAdded(old, snapshot: snapshot) else {
            guard let saved = old.createdRef else { return nil }
            guard old.type == item.type, !isMoved(current, to: records[0], maps: maps) else {
                return replaced(saved, type: old.type, with: item, snapshot: snapshot)
            }
            return EditTool().correction(of: saved, to: records[0], maps: maps, snapshot: snapshot).map { ToolOutput(cards: [$0]) }
        }
        
        var others = snapshot
        others.chatDrafts.removeAll { $0.id == old.id }
        let new = filled(draft(from: item, snapshot: others), from: old)
        return ToolOutput(cards: [.drafts(DraftsCard(drafts: card.drafts.map { $0.id == old.id ? new : $0 }))], replacedID: card.messageID)
    }
    
    private func replaced(_ saved: TargetRef, type: DraftType, with item: DraftItem, snapshot: AssistantSnapshot) -> ToolOutput? {
        guard let type = target(of: type), let words = RecordWords.text(of: saved, snapshot: snapshot) else { return nil }
        
        let row = WriteTarget(ref: saved, words: words, name: RecordWords.title(of: saved, snapshot: snapshot))
        let new = DraftsCard(drafts: [draft(from: item, snapshot: snapshot)])
        return ToolOutput(cards: [.drafts(new), .deletion(DeletionCard(type: type, rows: [row]))])
    }
    
    private func target(of type: DraftType) -> TargetType? {
        switch type {
        case .newGoal: .goal
        case .goalDeposit, .goalWithdrawal: .goalMove
        case .category, .balance: nil
        default: TargetType(rawValue: type.rawValue)
        }
    }
    
    private func match(of item: DraftItem, snapshot: AssistantSnapshot) -> (card: PostedDrafts, draft: DraftPayload)? {
        guard let last = snapshot.postedDrafts.first else { return nil }
        
        let new = DraftCodec.payload(item, calendar: snapshot.calendar)
        let name = RecordWords.name(of: new, snapshot: snapshot)
        let isNamed: (DraftPayload) -> Bool = { DraftDecorator.isSame(RecordWords.name(of: known($0, snapshot: snapshot), snapshot: snapshot), name) }
        let isRenamed = last.drafts.contains { $0.type == new.type && known($0, snapshot: snapshot).amount == new.amount }
        let isElsewhere = !new.title.isEmpty && !isRenamed && !last.drafts.contains(where: isNamed)
        let earlier = isElsewhere ? snapshot.postedDrafts.first { $0.drafts.contains(where: isNamed) } : nil
        
        let card = earlier ?? last
        let named = card.drafts.filter(isNamed)
        let similar = (named.isEmpty ? card.drafts : named).filter { $0.type == new.type }
        let choices = earlier == nil ? [card.drafts, named, similar] : [similar]
        return choices.first { $0.count == 1 }?.first.map { (card, $0) }
    }
    
    private func isMoved(_ old: DraftPayload, to record: DraftFields, maps: ContextMaps) -> Bool {
        let parents = [(maps.goals[record.goal], old.goalID), (maps.debts[record.debt], old.debtID), (maps.assets[record.asset], old.assetID)]
        return parents.contains { asked, own in asked != nil && own != nil && asked != own }
    }
    
    private func whole(_ record: DraftFields, from old: DraftPayload) -> DraftFields {
        var record = record
        record.note = record.note.nonEmpty ?? old.note
        record.currency = record.currency.nonEmpty ?? old.currency
        record.date = record.date.nonEmpty ?? old.day
        return record
    }
    
    private func filled(_ new: DraftPayload, from old: DraftPayload) -> DraftPayload {
        guard new.type == old.type else { return new }
        
        var draft = new
        draft.id = old.id
        draft.categoryID = new.categoryID ?? old.categoryID
        draft.reminder = new.reminder ?? old.reminder
        if new.needsGoal {
            draft.goalID = old.goalID
            draft.needsGoal = old.needsGoal
        }
        return draft
    }
    
    private func isAdded(_ draft: DraftPayload, snapshot: AssistantSnapshot) -> Bool {
        draft.done || saved(draft, snapshot: snapshot) != nil
    }
    
    private func known(_ draft: DraftPayload, snapshot: AssistantSnapshot) -> DraftPayload {
        saved(draft, snapshot: snapshot) ?? draft
    }
    
    private func saved(_ draft: DraftPayload, snapshot: AssistantSnapshot) -> DraftPayload? {
        draft.createdRef.flatMap { DraftCodec.payload(of: $0, snapshot: snapshot) }
    }
}
