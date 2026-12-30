//
//  SpendExportTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct SpendExportTests {
    private let today = Fixture.day("2026-11-27")
    
    @Test func incomeFileKeepsReceiptsOfRecurringIncomeAndSpendingStaysApart() async throws {
        let plan = Fixture.plan(first: "2026-11-05")
        let records = [
            Fixture.record(.income, 5_000, on: "2026-10-12", note: "Кэшбэк"),
            Fixture.record(.income, 90_000, on: "2026-11-05", plan: plan, planDay: "2026-11-05"),
            Fixture.record(.spending, 300, on: "2026-11-06")
        ]
        let file = SpendExporter().file(
            kind: .income,
            today: Fixture.day("2026-11-28"),
            baseCode: "RUB",
            baseAmount: { $0.amount },
            category: { _ in nil },
            load: { records }
        )
        let lines = try await file.text().split(separator: "\r\n")
        
        #expect(file.name == CSVBuilder().fileName(ExportSection.income.title, today: Fixture.day("2026-11-28")))
        #expect(lines.count == 3)
        #expect(lines.contains { $0.contains("2026-11-05") })
        #expect(lines.contains { $0.contains("2026-10-12") })
        #expect(!lines.contains { $0.contains("2026-11-06") })
    }
    
    @Test func incomeFileHasOnlyIncome() async throws {
        let rows = [
            Fixture.record(.income, 90_000, on: "2026-11-05", note: "Зарплата"),
            Fixture.record(.spending, 450, on: "2026-11-06", note: "Кофе"),
            Fixture.record(.income, 1_860, on: "2026-11-27", note: "Кэшбэк")
        ]
        let file = SpendExporter().file(kind: .income, today: today, baseCode: "RUB", baseAmount: { $0.amount }, category: { _ in nil }, load: { rows })
        let text = try await file.text()
        let lines = text.split(separator: "\r\n")
        
        #expect(file.name == CSVBuilder().fileName(ExportSection.income.title, today: today))
        #expect(lines.count == 3)
        #expect(lines[1].hasPrefix("2026-11-27"))
        #expect(lines[2].hasPrefix("2026-11-05"))
        #expect(!text.contains("Кофе"))
        #expect(SpendExporter().file(kind: .spending, today: today, baseCode: "RUB", baseAmount: { $0.amount }, category: { _ in nil }, load: { rows }).name == CSVBuilder().fileName(ExportSection.spends.title, today: today))
    }
    
    @Test func exportWithoutARateLeavesTheBaseColumnEmptyAndUncategorisedIsOther() async throws {
        let rows = [
            Fixture.record(.spending, 10, on: "2026-11-05", code: "USD"),
            Fixture.record(.spending, 450, on: "2026-11-01", code: "RUB")
        ]
        let file = SpendExporter().file(kind: .spending, today: today, baseCode: "RUB", baseAmount: { $0.currencyCode == "RUB" ? $0.amount : nil }, category: { _ in nil }, load: { rows })
        let lines = try await file.text().split(separator: "\r\n").map(String.init)
        
        #expect(lines.count == 3)
        #expect(lines[1].hasPrefix("2026-11-01"))
        #expect(lines[2].hasPrefix("2026-11-05"))
        #expect(lines[2].contains("USD,,") || lines[2].contains("USD;;"))
        #expect(lines.dropFirst().allSatisfy { $0.contains(L10n("Payments.Section.noCategory")) })
    }
}
