//
//  ImportReviewSummary.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ImportReviewSummary {
    enum Line: CaseIterable {
        case expenses
        case incomes
        case subscriptions
        case notAdded
    }
    
    enum Reason: CaseIterable {
        case inApp
        case cash
        case ownTransfer
        case pending
        case refunded
        case duplicate
        case ended
        
        init(_ exclusion: ImportDraft.Exclusion) {
            self = switch exclusion {
            case .inApp: .inApp
            case .cash: .cash
            case .ownTransfer: .ownTransfer
            case .pending: .pending
            case .refunded: .refunded
            case .duplicate: .duplicate
            case .ended: .ended
            }
        }
    }
    
    struct Total: Identifiable {
        let id: Line
        let count: Int
        let amounts: String?
    }
    
    struct Group: Identifiable {
        let id: Reason
        let drafts: [ImportDraft]
        let isAllIncluded: Bool
    }
    
    let expenses: [ImportDraft]
    let incomes: [ImportDraft]
    let subscriptions: [ImportDraft]
    let groups: [Group]
    let totals: [Total]
    let includedCount: Int
    let filesNeedingCurrency: [Int]
    
    init(drafts: [ImportDraft], money: MoneyFormatter) {
        var open: [Line: [ImportDraft]] = [:]
        var excluded: [Reason: [ImportDraft]] = [:]
        var partial: Set<Reason> = []
        var counts: [Line: Int] = [:]
        var sums: [Line: [String: Decimal]] = [:]
        var files: Set<Int> = []
        
        for draft in drafts {
            let line: Line = draft.payment != nil ? .subscriptions : draft.isIncome ? .incomes : .expenses
            
            if let reason = draft.exclusion.map({ Reason($0) }) {
                excluded[reason, default: []].append(draft)
                if !draft.isIncluded {
                    partial.insert(reason)
                }
            } else {
                open[line, default: []].append(draft)
            }
            
            counts[draft.isIncluded ? line : .notAdded, default: 0] += 1
            if draft.isIncluded, let spend = draft.spend {
                sums[line, default: [:]][spend.currencyCode, default: 0] += spend.amount
            }
            if draft.marks.contains(.currency) {
                files.insert(draft.file)
            }
        }
        
        expenses = open[.expenses] ?? []
        incomes = open[.incomes] ?? []
        subscriptions = open[.subscriptions] ?? []
        groups = Reason.allCases.compactMap { reason in
            excluded[reason].map { Group(id: reason, drafts: $0, isAllIncluded: !partial.contains(reason)) }
        }
        totals = Line.allCases.compactMap { line in
            let count = counts[line] ?? 0
            guard count > 0 || line == .expenses else { return nil }
            return Total(id: line, count: count, amounts: sums[line].map { Self.text(of: $0, money: money) })
        }
        includedCount = drafts.count - (counts[.notAdded] ?? 0)
        filesNeedingCurrency = files.sorted()
    }
    
    private static func text(of sums: [String: Decimal], money: MoneyFormatter) -> String {
        sums.sorted { ($0.value, $1.key) > ($1.value, $0.key) }
            .map { money.roundedStrings($0.value, code: $0.key).full }
            .joined(separator: "\n")
    }
}
