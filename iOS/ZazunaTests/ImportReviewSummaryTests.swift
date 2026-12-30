//
//  ImportReviewSummaryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct ImportReviewSummaryTests {
    private let money = MoneyFormatter(locale: Locale(identifier: "en_US"))
    
    private func spend(
        _ kind: JournalKind,
        _ amount: Decimal,
        code: String = "RUB",
        file: Int = 0,
        exclusion: ImportDraft.Exclusion? = nil,
        isIncluded: Bool = true,
        marks: Set<AIField> = []
    ) -> ImportDraft {
        let spend = Fixture.record(kind, amount, code: code)
        return ImportDraft(id: spend.id, file: file, spend: spend, exclusion: exclusion, isIncluded: isIncluded, marks: marks)
    }
    
    private func text(_ amounts: (Decimal, String)...) -> String {
        amounts.map { money.roundedStrings($0.0, code: $0.1).full }.joined(separator: "\n")
    }
    
    @Test func draftsAreSortedIntoSectionsGroupsAndTotals() {
        let dollars = spend(.spending, 20, code: "USD", file: 2, marks: [.currency])
        let coffee = spend(.spending, 300)
        let skipped = spend(.spending, 100, isIncluded: false)
        let salary = spend(.income, 900, file: 1, marks: [.currency])
        let payment = ImportDraft(id: UUID(), file: 1, payment: Fixture.payment(), isIncluded: true, marks: [.currency, .date])
        let pending = spend(.spending, 70, exclusion: .pending, isIncluded: false)
        let pendingOn = spend(.spending, 50, exclusion: .pending)
        let known = spend(.spending, 10, exclusion: .inApp("Netflix"))
        
        let summary = ImportReviewSummary(drafts: [dollars, coffee, pending, skipped, salary, payment, pendingOn, known], money: money)
        
        #expect(summary.expenses.map(\.id) == [dollars.id, coffee.id, skipped.id])
        #expect(summary.incomes.map(\.id) == [salary.id])
        #expect(summary.subscriptions.map(\.id) == [payment.id])
        #expect(summary.groups.map(\.id) == [.inApp, .pending])
        #expect(summary.groups.map { $0.drafts.map(\.id) } == [[known.id], [pending.id, pendingOn.id]])
        #expect(summary.groups.map(\.isAllIncluded) == [true, false])
        #expect(summary.totals.map(\.id) == [.expenses, .incomes, .subscriptions, .notAdded])
        #expect(summary.totals.map(\.count) == [4, 1, 1, 2])
        #expect(summary.totals.map(\.amounts) == [text((360, "RUB"), (20, "USD")), text((900, "RUB")), nil, nil])
        #expect(summary.includedCount == 6)
        #expect(summary.filesNeedingCurrency == [1, 2])
    }
    
    @Test func emptyTotalsAreLeftOutExceptTheExpenses() {
        let summary = ImportReviewSummary(drafts: [], money: money)
        
        #expect(summary.totals.map(\.id) == [.expenses])
        #expect(summary.totals.map(\.count) == [0])
        #expect(summary.totals.map(\.amounts) == [nil])
        #expect(summary.groups.isEmpty)
        #expect(summary.includedCount == 0)
        #expect(summary.filesNeedingCurrency.isEmpty)
    }
    
    @Test func equalSumsAreListedByTheirCode() {
        let codes = ["USD", "GEL", "EUR", "RUB", "AMD"]
        let summary = ImportReviewSummary(drafts: codes.map { spend(.spending, 20, code: $0) }, money: money)
        
        #expect(summary.totals.first?.amounts == text((20, "AMD"), (20, "EUR"), (20, "GEL"), (20, "RUB"), (20, "USD")))
    }
}
