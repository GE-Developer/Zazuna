//
//  DeletionCardFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct DeletionCardFactory {
    let writer: CardWriter
    let rows: CardRowFactory
    let values: CardValueFormatter
    var ops: (@MainActor () -> CardOpFactory)?
    
    private let reader = RecordReader()
    private let titles = CommonTitles()
    
    func item(for card: DeletionCard, id: UUID) -> DeletionCardItem {
        let states = card.rows.map { writer.state(of: $0) }
        let readyCount = states.filter { $0 == .ready }.count
        let isBulk = card.isBulk && readyCount > 1
        let isFolded = card.isBulk && readyCount == 0 && !card.rows.contains { reader.isLocked($0.ref) }
        let rows = isFolded ? [foldedRow(states: states)] : zip(card.rows, states).enumerated().map { index, pair in
            row(of: pair.0, id: index, state: pair.1, card: card, hasButton: !isBulk, isProminent: readyCount == 1)
        }
        let list = WriteListFactory(values: values, now: self.rows.now, ops: ops).item(
            rows: rows,
            button: isBulk ? bulkButton(for: card.type, count: readyCount) : nil,
            isEvery: card.isEvery == true,
            note: note(of: card),
            query: card.query
        )
        return DeletionCardItem(id: id, summary: list.summary(verb: titles.delete), list: list)
    }
    
    private func note(of card: DeletionCard) -> String? {
        guard card.isEvery == true, card.query != nil, let total = card.total else { return card.isNarrowed ? L10n("Assistant.narrow") : nil }
        return String(format: L10n("Assistant.deletePart"), card.rows.count, total)
    }
    
    private func bulkButton(for type: TargetType, count: Int) -> CardButtonItem {
        let label = writer.bulkDeleteQuestion(for: type, count: count)
        return CardButtonItem(title: String(format: L10n("Assistant.deleteCount"), count), label: label, tap: .all, isDestructive: true, isProminent: true)
    }
    
    private func foldedRow(states: [CardRowState]) -> WriteRowItem {
        let doneCount = states.filter { $0 == .done }.count
        let title = L10n("\(doneCount == 0 ? states.count : doneCount) Chat.records")
        
        return WriteRowItem(
            id: 0,
            record: CardRowItem(id: 0, ref: nil, name: title, content: .deleted(title: title)),
            effect: nil,
            status: status(of: doneCount == 0 ? .gone : .done),
            button: nil,
            editedRef: nil
        )
    }
    
    private func row(of target: WriteTarget, id: Int, state: CardRowState, card: DeletionCard, hasButton: Bool, isProminent: Bool) -> WriteRowItem {
        let record = record(of: target, id: id, state: state)
        let button = state == .ready ? record.map { record in
            CardButtonItem(title: titles.delete, label: "\(titles.delete) \(record.name)", tap: .row(id), isDestructive: true, isProminent: isProminent)
        } : nil
        
        return WriteRowItem(
            id: id,
            record: record,
            effect: state == .ready ? balanceText(of: card) : nil,
            status: record?.isLocked == true ? nil : status(of: state),
            button: hasButton ? button : nil,
            editedRef: nil
        )
    }
    
    private func record(of target: WriteTarget, id: Int, state: CardRowState) -> CardRowItem? {
        switch state {
        case .ready: rows.item(for: target.ref, id: id)
        case .done: deletedRow(of: target, id: id)
        case .already, .gone: reader.isLocked(target.ref) ? rows.item(for: target.ref, id: id) : deletedRow(of: target, id: id)
        }
    }
    
    private func deletedRow(of target: WriteTarget, id: Int) -> CardRowItem? {
        target.name.map { CardRowItem(id: id, ref: nil, name: $0, content: .deleted(title: $0)) }
    }
    
    private func status(of state: CardRowState) -> CardStatusItem? {
        switch state {
        case .ready: nil
        case .done: CardStatusItem(text: L10n("Assistant.deleted"), isDone: true)
        case .already, .gone: CardStatusItem(text: L10n("Assistant.gone"), isDone: false)
        }
    }
    
    private func balanceText(of card: DeletionCard) -> String? {
        guard let before = card.balanceBefore, let after = card.balanceAfter else { return nil }
        return String(format: L10n("Assistant.balanceChange"), values.text(.money(before)), values.text(.money(after)))
    }
}
