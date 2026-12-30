//
//  ExportFileTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct ExportFileTests {
    private let stack = CoreDataStack(storeURL: URL(fileURLWithPath: "/dev/null"))
    private let today = Fixture.day("2026-11-28")
    
    private var separator: Character {
        (Locale.current.decimalSeparator ?? ".") == "," ? ";" : ","
    }
    
    private func lines(_ file: CSVFile) async throws -> [String] {
        try await file.text().dropFirst().split(separator: "\r\n", omittingEmptySubsequences: false).map(String.init).filter { !$0.isEmpty }
    }
    
    private func cells(_ line: String) -> [String] {
        var result: [String] = []
        var cell = ""
        var isQuoted = false
        var previous: Character?
        
        for character in line {
            if character == "\"" {
                if !isQuoted, previous == "\"" { cell.append("\"") }
                isQuoted.toggle()
            } else if character == separator, !isQuoted {
                result.append(cell)
                cell = ""
            } else {
                cell.append(character)
            }
            
            previous = character
        }
        
        result.append(cell)
        return result
    }
    
    private func journalFile(_ spends: [Spend], kind: JournalKind = .spending) -> CSVFile {
        SpendExporter().file(kind: kind, today: today, baseCode: "RUB", baseAmount: { $0.amount }, category: { _ in nil }, load: { spends })
    }
    
    @Test func everyCountOnTheScreenIsTheNumberOfRowsInItsFile() async throws {
        let payments = PaymentStore(stack: stack, purchases: Fixture.purchases())
        let spends = SpendStore(stack: stack)
        let incomes = SpendStore(stack: stack, kind: .income)
        let plans = IncomePlanStore(stack: stack, incomes: incomes)
        let plan = Fixture.plan(first: "2026-10-05")
        try plans.save(plan)
        try payments.save(Fixture.payment(name: "Netflix", first: "2026-01-15"))
        try payments.save(Fixture.payment(name: "Аренда", kind: .expense, first: "2026-01-15", last: "2026-06-15"))
        try spends.save(Fixture.record(.spending, 300, on: "2026-11-01"))
        try spends.save(Fixture.record(.spending, 200, on: "2026-10-01"))
        try spends.save(Fixture.record(.spending, 100, on: "2025-12-31"))
        try incomes.save(Fixture.record(.income, 5_000, on: "2026-11-12"))
        try incomes.save(Fixture.record(.income, 90_000, on: "2026-11-05", plan: plan, planDay: "2026-11-05"))
        
        let builder = CSVBuilder()
        let paymentFile = PaymentExporter().file(for: payments.payments, today: today) { _ in nil }
        let spendFile = journalFile(spends.allSpends())
        let incomeFile = journalFile(incomes.allSpends(), kind: .income)
        let paymentLines = try await lines(paymentFile)
        let spendLines = try await lines(spendFile)
        let incomeLines = try await lines(incomeFile)
        
        #expect(paymentLines.count - 1 == payments.payments.count)
        #expect(spendLines.count - 1 == spends.allSpends().count)
        #expect(incomeLines.count - 1 == incomes.allSpends().count)
        #expect(spendLines.dropFirst().map { String($0.prefix(10)) } == ["2025-12-31", "2026-10-01", "2026-11-01"])
        #expect(ExportSection.allCases == [.payments, .spends, .income, .goals, .debts])
        #expect(paymentFile.name == builder.fileName(ExportSection.payments.title, today: today))
        #expect(spendFile.name == builder.fileName(ExportSection.spends.title, today: today))
        #expect(incomeFile.name == builder.fileName(ExportSection.income.title, today: today))
    }
    
    @Test func pausedEndedAndActivePaymentsCarryTheirStatus() async throws {
        var paused = Fixture.payment(name: "Пауза", first: "2026-01-15")
        paused.togglePause(today: Fixture.day("2026-10-01"))
        let ended = Fixture.payment(name: "Конец", first: "2026-01-15", last: "2026-06-15")
        let endsToday = Fixture.payment(name: "Сегодня", first: "2026-01-28", last: "2026-11-28")
        let future = Fixture.payment(name: "Потом", first: "2027-01-10")
        let file = PaymentExporter().file(for: [paused, ended, endsToday, future], today: today) { _ in nil }
        let rows = try await lines(file).dropFirst().map { cells($0) }
        let status = Dictionary(uniqueKeysWithValues: rows.map { ($0[1], $0[11]) })
        let next = Dictionary(uniqueKeysWithValues: rows.map { ($0[1], $0[7]) })
        
        #expect(status["Пауза"] == L10n("Export.inactive"))
        #expect(next["Пауза"] == "")
        #expect(status["Конец"] == L10n("Due.finished"))
        #expect(next["Конец"] == "")
        #expect(status["Сегодня"] == L10n("Export.active"))
        #expect(next["Сегодня"] == "2026-11-28")
        #expect(status["Потом"] == L10n("Export.active"))
        #expect(next["Потом"] == "2027-01-10")
        #expect(rows.count == 4)
    }
    
    @Test(arguments: ["=HYPERLINK(\"http://x\")", "+7 999 000-00-00", "-2+3+cmd|' /C calc'!A0", "@SUM(A1)", "=1;2"])
    func formulasNeverReachTheSpreadsheet(name: String) async throws {
        let payment = Fixture.payment(name: name, first: "2026-01-15")
        let note = Fixture.record(.spending, 10, on: "2026-11-01", note: name)
        let paymentLines = try await lines(PaymentExporter().file(for: [payment], today: today) { _ in nil })
        let spendLines = try await lines(journalFile([note]))
        let paymentRow = try #require(paymentLines.last)
        let spendRow = try #require(spendLines.last)
        
        #expect(cells(paymentRow)[1] == "'" + name)
        #expect(cells(spendRow)[5] == "'" + name)
    }
    
    @Test(arguments: ["\t=1+1", "\r=1+1"])
    func formulasBehindATabOrReturnAreProtectedToo(name: String) async throws {
        let note = Fixture.record(.spending, 10, on: "2026-11-01", note: name)
        let rows = try await lines(journalFile([note]))
        let row = try #require(rows.last)
        
        #expect(cells(row)[5] == "'" + name)
    }
    
    @Test func negativeNumbersStayNumbers() {
        let builder = CSVBuilder(locale: Locale(identifier: "en_US"))
        let text = builder.text(header: ["a"], rows: [["-100"], ["+5.5"], ["-"], ["-1,000"]])
        
        #expect(text == "\u{FEFF}a\r\n-100\r\n+5.5\r\n'-\r\n\"-1,000\"\r\n")
    }
    
    @Test func aSpendFileLoadsOnDemandWithItsExactText() async throws {
        let usage = try Usage()
        let food = try usage.categories.add(name: "Еда", kind: .spending)
        let file = SpendExporter().file(
            kind: .spending,
            today: today,
            baseCode: "RUB",
            baseAmount: { $0.currencyCode == "RUB" ? $0.amount : nil },
            category: { $0.categoryID == food ? "Еда" : nil },
            load: { [spends = usage.spends] in try await spends.load() }
        )
        try usage.spends.save(Fixture.record(.spending, Decimal(string: "1500.5")!, on: "2026-11-02", note: "Кофе, чай", categoryID: food))
        try usage.spends.save(Fixture.record(.spending, 10, on: "2026-11-01", code: "USD", note: "Такси"))
        try usage.incomes.save(Fixture.record(.income, 900, on: "2026-11-03", note: "Кэшбэк"))
        let titles = CommonTitles()
        let header = [titles.date, titles.amount, titles.currency, String(format: L10n("Export.baseAmount"), "RUB"), titles.category, titles.note]
        let other = PaymentCategory.noCategoryTitle
        let decimalComma = [
            header.joined(separator: ";"),
            "2026-11-01;10;USD;;\(other);Такси",
            "2026-11-02;1500,5;RUB;1500,5;Еда;Кофе, чай"
        ]
        let decimalPoint = [
            header.joined(separator: ","),
            "2026-11-01,10,USD,,\(other),Такси",
            "2026-11-02,1500.5,RUB,1500.5,Еда,\"Кофе, чай\""
        ]
        let lines = (separator == ";" ? decimalComma : decimalPoint).joined(separator: "\r\n")
        
        let text = try await file.text()
        
        #expect(text == "\u{FEFF}\(lines)\r\n")
    }
}

@MainActor
struct PaymentExportTests {
    private let exporter = PaymentExporter()
    private let today = Fixture.day("2026-03-10")
    
    private func rows(_ payments: [Payment]) async throws -> [String] {
        let text = try await exporter.file(for: payments, today: today) { _ in nil }.text()
        return Array(text.dropFirst().components(separatedBy: "\r\n").dropFirst().dropLast())
    }
    
    @Test func finishedPaymentIsNotExportedAsActive() async throws {
        let finished = Fixture.payment(name: "Кредит", kind: .expense, first: "2025-01-10", last: "2026-01-10")
        let row = try await rows([finished])[0]
        
        #expect(!row.hasSuffix("Export.active"))
    }
    
    @Test func pausedPaymentIsExportedWithoutANextDate() async throws {
        var paused = Fixture.payment(name: "Spotify", first: "2026-01-10")
        paused.togglePause(today: Fixture.day("2026-02-20"))
        let row = try await rows([paused])[0]
        
        #expect(row.hasSuffix("Export.inactive"))
        #expect(!row.contains("2026-03-10"))
        #expect(row.contains("2026-01-10"))
    }
    
    @Test func activePaymentHasItsNextDateAndEscapedName() async throws {
        let payment = Fixture.payment(name: "Say \"hi\"; ok, fine", amount: Decimal(string: "9.99"), first: "2026-01-10")
        let row = try await rows([payment])[0]
        
        #expect(row.contains("\"Say \"\"hi\"\"; ok, fine\""))
        #expect(row.contains("2026-03-10"))
        #expect(row.contains("9.99") || row.contains("9,99"))
        #expect(row.hasSuffix("Export.active"))
    }
    
    @Test func paymentWithoutAmountHasAnEmptyAmount() async throws {
        let row = try await rows([Fixture.payment(name: "Счёт", amount: nil)])[0]
        
        #expect(row.contains("Счёт,,RUB") || row.contains("Счёт;;RUB"))
    }
}

struct CSVBuilderTests {
    private let english = CSVBuilder(locale: Locale(identifier: "en_US"))
    private let russian = CSVBuilder(locale: Locale(identifier: "ru_RU"))
    
    @Test func englishUsesCommasAndQuotesWhenNeeded() {
        let text = english.text(header: ["Name", "Amount"], rows: [["Netflix, Inc", english.number(Decimal(string: "1.5")!)]])
        
        #expect(text == "\u{FEFF}Name,Amount\r\n\"Netflix, Inc\",1.5\r\n")
    }
    
    @Test func russianUsesSemicolonsAndDecimalComma() {
        let text = russian.text(header: ["Название", "Сумма"], rows: [["Кафе", russian.number(Decimal(string: "1.5")!)]])
        
        #expect(text == "\u{FEFF}Название;Сумма\r\nКафе;1,5\r\n")
    }
    
    @Test func quotesAndLineBreaksAreEscaped() {
        let text = english.text(header: ["Note"], rows: [["He said \"hi\""], ["two\nlines"]])
        
        #expect(text == "\u{FEFF}Note\r\n\"He said \"\"hi\"\"\"\r\n\"two\nlines\"\r\n")
    }
    
    @Test func fileNameHasTheAppNameAndDay() {
        #expect(english.fileName("Payments", today: Fixture.day("2026-03-10")) == "Zazuna-Payments-2026-03-10.csv")
    }
    
    @Test func fileNameKeepsOnlySafeCharacters() {
        let day = Fixture.day("2026-03-10")
        
        #expect(english.fileName("Разовые расходы", today: day) == "Zazuna-Разовые-расходы-2026-03-10.csv")
        #expect(english.fileName("One-Time Expenses", today: day) == "Zazuna-One-Time-Expenses-2026-03-10.csv")
        #expect(english.fileName("A/B: C?", today: day) == "Zazuna-A-B-C-2026-03-10.csv")
    }
}
