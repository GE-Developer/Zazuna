//
//  ChangeCardFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct ChangeCardFactory {
    let writer: CardWriter
    let rows: CardRowFactory
    let lines: ChangeLineFactory
    
    private let categories = CategoryStore.shared
    private let balance = BalanceSettings.shared
    private let rule = CategoryNameRule()
    private let settings = SettingRowFactory()
    private let onCode = "on"
    
    func item(for card: ChangeCard, id: UUID) -> ChangeCardItem {
        card.target.map { record(card, target: $0, id: id) } ?? setting(card, id: id)
    }
    
    // MARK: - Records
    
    private func record(_ card: ChangeCard, target: TargetRef, id: UUID) -> ChangeCardItem {
        let row = rows.item(for: target)
        let isGone = row.isDeleted || !row.isLocked && !card.done && writer.state(of: WriteTarget(ref: target)) == .gone
        let isRename = if case .category = target { true } else { false }
        let verb = isRename ? L10n("Assistant.apply") : L10n("Assistant.review")
        let status = isGone ? CardStatusItem(text: L10n("Assistant.gone"), isDone: false) : self.status(of: card, target: target, isRename: isRename)
        let lines = isGone || row.isLocked ? [] : self.lines.items(for: card.lines, target: target)
        
        return ChangeCardItem(
            id: id,
            summary: ([row.name] + lines.map { $0.text } + [status?.text].compactMap(\.self)).filter { !$0.isEmpty }.joined(separator: ", "),
            target: isGone ? nil : row,
            title: nil,
            lines: lines,
            status: status,
            button: status == nil && !row.isLocked ? CardButtonItem(title: verb, label: "\(verb) \(row.name)", tap: .row(0), isProminent: true) : nil
        )
    }
    
    private func status(of card: ChangeCard, target: TargetRef, isRename: Bool) -> CardStatusItem? {
        guard !card.done else { return CardStatusItem(text: isRename ? L10n("Assistant.applied") : L10n("Assistant.saved"), isDone: true) }
        
        guard case .category(let id) = target, let category = categories.category(id: id), let proposal = card.proposal else { return nil }
        guard category.title != proposal.title else { return CardStatusItem(text: L10n("Assistant.applied"), isDone: true) }
        guard !rule.isValid(proposal.title, kind: category.kind, among: categories.categories, editing: id) else { return nil }
        return CardStatusItem(text: L10n("Categories.Editor.message"), isDone: false)
    }
    
    // MARK: - Settings
    
    private func setting(_ card: ChangeCard, id: UUID) -> ChangeCardItem {
        let title = card.setting.map { settings.title(of: $0) }
        let lines = self.lines.items(for: card.lines, target: nil)
        let isApplied = card.done || isSettled(card)
        let status = isApplied ? CardStatusItem(text: L10n("Assistant.applied"), isDone: true) : nil
        let verb = L10n("Assistant.apply")
        let button = CardButtonItem(title: verb, label: [verb, title].compactMap(\.self).joined(separator: " "), tap: .row(0), isProminent: true)
        
        return ChangeCardItem(
            id: id,
            summary: [title, lines.first?.after, status?.text].compactMap(\.self).joined(separator: ", "),
            target: nil,
            title: isApplied ? title : nil,
            lines: isApplied ? [] : lines,
            status: status,
            button: isApplied ? nil : button
        )
    }
    
    private func isSettled(_ card: ChangeCard) -> Bool {
        guard card.setting != .balance else { return balance.isOn == (card.value == onCode) }
        return card.lines.first.map { $0.before == $0.after } ?? false
    }
}
