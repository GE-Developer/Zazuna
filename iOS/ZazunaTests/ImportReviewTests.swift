//
//  ImportReviewTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct ImportReviewTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tbilisi")!
        return calendar
    }()
    private let cafe = UUID()
    private let salary = UUID()
    
    private var today: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 12))!
    }
    
    private var builder: ImportReviewBuilder {
        ImportReviewBuilder(
            calendar: calendar,
            knownCodes: ["GEL", "USD", "EUR"],
            entryCode: "GEL",
            categories: [0: AICategoryRef(id: cafe, kind: .spending), 1: AICategoryRef(id: salary, kind: .income)],
            today: today
        )
    }
    
    // MARK: - Planner
    
    @Test func tablesAreCutIntoNumberedPartsWithTheirHeader() {
        var rows = [["Date", "Details", "Amount"]]
        for day in 1...250 {
            rows.append(["\(day % 28 + 1)/11/2026", "Payment - Merchant: Shop \(day)", "-\(day).50"])
        }
        let file = ImportFile(name: "a.csv", kind: .table, hash: "h", content: .tables([ImportTable(name: "Sheet1", rows: rows)]))
        let parts = ImportPlanner(maxRows: 100, headerRows: 1).parts(of: file, index: 0)
        
        #expect(parts.count == 3)
        #expect(parts.allSatisfy { $0.pages == 1 })
        #expect(parts[0].text.hasPrefix("Sheet: Sheet1\n1\tDate\tDetails\tAmount\n2\t"))
        #expect(parts[1].text.contains("\nHeader\tDate\tDetails\tAmount\n102\t"))
        #expect(parts[0].rows.contains(1) && parts[0].rows.contains(101) && !parts[0].rows.contains(102))
        #expect(parts[0].expected == 100)
        #expect(parts[2].expected == 50)
        #expect(parts[2].span == 202...251)
    }
    
    @Test func headerRowsAreNumberedOnlyInTheFirstPart() {
        var rows = [["Date", "Details", "Amount"], ["Card", "4821", ""], ["", "", ""]]
        for day in 1...150 {
            rows.append(["\(day % 28 + 1)/11/2026", "Shop \(day)", "-\(day).50"])
        }
        let file = ImportFile(name: "a.csv", kind: .table, hash: "h", content: .tables([ImportTable(name: "Sheet1", rows: rows)]))
        let parts = ImportPlanner().parts(of: file, index: 0)
        
        #expect(parts.count == 2)
        #expect(parts[0].rows.contains(1) && parts[0].rows.contains(2))
        #expect(!parts[1].rows.contains(1) && !parts[1].rows.contains(2))
        #expect(parts[1].text.contains("\nHeader\tDate\tDetails\tAmount\n"))
        #expect(!parts[1].text.contains("\n1\tDate"))
    }
    
    @Test func aRowReturnedByTwoPartsIsAddedOnce() {
        let first = textPart(file: 0, rows: [5, 6])
        let second = textPart(file: 0, rows: [5, 7])
        let row5 = row(5, "2026-12-01", "Wolt", "25", "GEL", "out")
        let drafts = builder.drafts(parts: [(first, ImportPartAnswer(transactions: [row5])), (second, ImportPartAnswer(transactions: [row5]))], sources: sources(1), existing: .init())
        
        #expect(drafts.count == 1)
    }
    
    @Test func longTableRowsMakeSmallerParts() {
        var rows = [["Date", "Details", "Amount"]]
        for day in 1...60 {
            rows.append(["\(day % 28 + 1)/11/2026", String(repeating: "Payment to a very long merchant name ", count: 10), "-\(day).50"])
        }
        let file = ImportFile(name: "a.csv", kind: .table, hash: "h", content: .tables([ImportTable(name: "Sheet1", rows: rows)]))
        let parts = ImportPlanner(maxRows: 100, maxChars: 12_000, headerRows: 1).parts(of: file, index: 0)
        
        #expect(parts.count == 2)
        #expect(parts.allSatisfy { $0.text.count <= 16_000 })
        #expect(parts.reduce(0) { $0 + $1.expected } == 60)
    }
    
    @Test func pdfPagesBecomeNumberedLinesAndScansBecomeImages() {
        let text = (1...30).map { "0\($0 % 9 + 1)/12/2026\tCoffee\t-3.50" }.joined(separator: "\n")
        let pages = [
            ImportPDFPage(number: 1, text: "Statement for MIKHAIL\n" + text),
            ImportPDFPage(number: 2, text: nil),
            ImportPDFPage(number: 3, text: nil),
            ImportPDFPage(number: 4, text: text)
        ]
        let file = ImportFile(name: "s.pdf", kind: .pdf, hash: "h", content: .pdf(pages: pages, data: Data()))
        let parts = ImportPlanner().parts(of: file, index: 2)
        
        #expect(parts.count == 3)
        #expect(parts[0].text.hasPrefix("--- Page 1 ---\n1\tStatement for MIKHAIL\n2\t"))
        #expect(parts[0].expected == 30)
        #expect(parts[1].images == [.pdfPage(2), .pdfPage(3)])
        #expect(parts[1].pages == 2)
        #expect(parts[2].text.hasPrefix("--- Page 4 ---\n32\t"))
        #expect(parts.allSatisfy { $0.file == 2 })
    }
    
    @Test func screenshotsOverlapByOneImage() {
        let file = ImportFile(name: "Screenshots", kind: .images, hash: "h", content: .images(Array(repeating: Data(), count: 17)))
        let parts = ImportPlanner(maxImages: 8).parts(of: file, index: 0)
        
        #expect(parts.map(\.images.count) == [8, 8, 3])
        #expect(parts[1].images.first == .photo(7))
        #expect(parts.map(\.overlapsPrevious) == [false, true, true])
        #expect(parts.reduce(0) { $0 + $1.pages } == 19)
    }
    
    @Test func theProbeExcerptIsShortAndMasked() {
        let table = ImportTable(name: "Details", rows: [["Owner", "MIKHAIL"], ["Account", "GB82WEST12345698765432"]])
        let files = [
            ImportFile(name: "a.xlsx", kind: .table, hash: "h", content: .tables([table])),
            ImportFile(name: "shots", kind: .images, hash: "i", content: .images([Data(), Data()])),
            ImportFile(name: "scan.pdf", kind: .pdf, hash: "j", content: .pdf(pages: [ImportPDFPage(number: 1, text: nil)], data: Data()))
        ]
        let excerpt = ImportPlanner().excerpt(of: files)
        
        #expect(excerpt.text.contains("=== File 0: table, sheets: Details (2 rows) ==="))
        #expect(excerpt.text.contains("2\tAccount\t••5432"))
        #expect(excerpt.text.contains("=== File 1: 2 screenshots ==="))
        #expect(excerpt.images.map(\.file) == [1, 2])
        #expect(excerpt.images.map(\.image) == [.photo(0), .pdfPage(1)])
    }
    
    // MARK: - Review
    
    @Test func rowsBecomeRecordsWithStableIdsAndMarks() {
        let part = textPart(file: 0, rows: [10, 11, 12])
        let answer = ImportPartAnswer(transactions: [
            row(10, "2026-12-01", "Wolt", "25.00", "GEL", "out", category: 0),
            row(11, "2026-12-02", "Salary", "3000", "", "in", kind: "income", category: 1),
            row(11, "2026-12-02", "Salary bonus", "100", "XXX", "in", kind: "income", category: 0),
            row(99, "2026-10-01", "Old", "5", "USD", "out")
        ])
        let sources = [0: ImportReviewBuilder.Source(index: 0, hash: "file", statement: AIStatement(currency: "GEL", from: "2026-11-01", to: "2026-12-08"))]
        let drafts = builder.drafts(parts: [(part, answer)], sources: sources, existing: .init())
        
        #expect(drafts.count == 4)
        let wolt = drafts.first { $0.spend?.note == "Wolt" }
        #expect(wolt?.spend?.kind == .spending)
        #expect(wolt?.spend?.categoryID == cafe)
        #expect(wolt?.id == UUID.imported(file: "file", row: "r/10/0"))
        #expect(wolt?.isIncluded == true)
        #expect(wolt?.marks.isEmpty == true)
        let salaryRow = drafts.first { $0.spend?.note == "Salary" }
        #expect(salaryRow?.spend?.currencyCode == "GEL")
        #expect(salaryRow?.spend?.categoryID == salary)
        let bonus = drafts.first { $0.spend?.note == "Salary bonus" }
        #expect(bonus?.id == UUID.imported(file: "file", row: "r/11/1"))
        #expect(bonus?.spend?.categoryID == nil)
        let old = drafts.first { $0.spend?.note == "Old" }
        #expect(old?.marks == [.date])
        #expect(old?.id == UUID.imported(file: "file", row: "c/2026-10-01/5/USD/out/old/0"))
        
        let again = builder.drafts(parts: [(textPart(file: 0, rows: [10, 11, 12]), answer)], sources: sources, existing: .init())
        #expect(Set(again.map(\.id)) == Set(drafts.map(\.id)))
    }
    
    @Test func pendingOwnTransfersAndCashAreOffByDefault() {
        let answer = ImportPartAnswer(transactions: [
            row(1, "2026-12-01", "Shop", "10", "GEL", "out", pending: true),
            row(2, "2026-12-01", "To my USD account", "20", "GEL", "out", kind: "own_transfer"),
            row(3, "2026-12-01", "ATM", "50", "GEL", "out", kind: "cash_withdrawal")
        ])
        let drafts = builder.drafts(parts: [(textPart(file: 0, rows: [1, 2, 3]), answer)], sources: sources(1), existing: .init())
        
        #expect(drafts.first { $0.spend?.note == "Shop" }?.exclusion == .pending)
        #expect(drafts.first { $0.spend?.note == "To my USD account" }?.exclusion == .ownTransfer)
        #expect(drafts.first { $0.spend?.note == "ATM" }?.exclusion == .cash)
        #expect(drafts.allSatisfy { !$0.isIncluded })
    }
    
    @Test func recordsAlreadyInZazunaAndScheduledChargesAreFound() {
        let day = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!
        let existing = ImportReviewBuilder.Existing(
            spends: [Spend(kind: .spending, amount: 12, currencyCode: "GEL", day: day, note: "Lunch")],
            payments: [Payment(name: "Netflix", amount: Decimal(string: "9.99"), currencyCode: "USD", cycle: .monthly, firstBillDate: calendar.date(from: DateComponents(year: 2026, month: 1, day: 3))!)]
        )
        let answer = ImportPartAnswer(transactions: [
            row(1, "2026-12-02", "Lunch place", "12", "GEL", "out"),
            row(2, "2026-12-04", "NETFLIX.COM", "10.49", "USD", "out"),
            row(3, "2026-12-04", "Spotify", "9.99", "USD", "out"),
            row(4, "2026-12-08", "Wolt", "9.99", "USD", "out")
        ])
        let drafts = builder.drafts(parts: [(textPart(file: 0, rows: [1, 2, 3, 4]), answer)], sources: sources(1), existing: existing)
        
        #expect(drafts.first { $0.spend?.note == "Lunch place" }?.exclusion == .inApp(nil))
        #expect(drafts.first { $0.spend?.note == "NETFLIX.COM" }?.exclusion == .inApp("Netflix"))
        #expect(drafts.first { $0.spend?.note == "Spotify" }?.exclusion == nil)
        #expect(drafts.first { $0.spend?.note == "Wolt" }?.exclusion == nil)
    }
    
    @Test func aSubscriptionSavedUnderItsOfficialNameIsFoundByAnotherSpelling() {
        var builder = builder
        builder.catalog = Catalog.services
        let existing = ImportReviewBuilder.Existing(payments: [Fixture.payment(name: "Disney+"), Fixture.payment(name: "Netflix")])
        let answer = ImportPartAnswer(subscriptions: ["Disney Plus", "Нетфликс", "Hulu"].map {
            ImportPartSubscription(name: $0, amount: "10", currency: "USD", cycle: "monthly", nextDate: "2026-12-12", active: true)
        })
        let drafts = builder.drafts(parts: [(textPart(file: 0, rows: []), answer)], sources: sources(1), existing: existing)
        
        #expect(drafts.first { $0.payment?.name == "Disney Plus" }?.exclusion == .inApp("Disney Plus"))
        #expect(drafts.first { $0.payment?.name == "Нетфликс" }?.exclusion == .inApp("Нетфликс"))
        #expect(drafts.first { $0.payment?.name == "Hulu" }?.isIncluded == true)
    }
    
    @Test func pairsAcrossFilesRefundsAndDuplicates() {
        let first = ImportPartAnswer(transactions: [
            row(1, "2026-12-01", "Transfer to savings", "500", "GEL", "out", kind: "transfer_out"),
            row(2, "2026-12-02", "Zara", "80", "GEL", "out"),
            row(3, "2026-12-03", "Bolt", "7", "GEL", "out"),
            row(4, "2026-12-01", "Coffee", "5", "GEL", "out"),
            row(5, "2026-12-01", "Coffee", "5", "GEL", "out")
        ])
        let second = ImportPartAnswer(transactions: [
            row(1, "2026-12-02", "From card", "500", "GEL", "in", kind: "transfer_in"),
            row(2, "2026-12-10", "Zara refund", "80", "GEL", "in", kind: "refund"),
            row(3, "2026-12-03", "Bolt", "7", "GEL", "out")
        ])
        let drafts = builder.drafts(
            parts: [(textPart(file: 0, rows: [1, 2, 3, 4, 5]), first), (textPart(file: 1, rows: [1, 2, 3]), second)],
            sources: sources(2),
            existing: .init()
        )
        
        #expect(drafts.first { $0.spend?.note == "Transfer to savings" }?.exclusion == .ownTransfer)
        #expect(drafts.first { $0.spend?.note == "From card" }?.exclusion == .ownTransfer)
        #expect(drafts.first { $0.spend?.note == "Zara" }?.exclusion == .refunded)
        #expect(drafts.first { $0.spend?.note == "Zara refund" }?.exclusion == .refunded)
        let bolts = drafts.filter { $0.spend?.note == "Bolt" }
        #expect(bolts.first { $0.file == 0 }?.exclusion == nil)
        #expect(bolts.first { $0.file == 1 }?.exclusion == .duplicate)
        #expect(drafts.filter { $0.spend?.note == "Coffee" }.allSatisfy { $0.isIncluded })
    }
    
    @Test func overlappingScreenshotsAndSubscriptions() {
        let previous = ImportPart(id: UUID(), file: 0, pages: 8, text: "", images: (0..<8).map { .photo($0) }, rows: [], expected: 0, overlapsPrevious: false, span: 1...8)
        let overlap = ImportPart(id: UUID(), file: 0, pages: 2, text: "", images: [.photo(7), .photo(8)], rows: [], expected: 0, overlapsPrevious: true, span: 8...9)
        let answer = ImportPartAnswer(
            transactions: [
                ImportPartRow(row: -1, image: 0, date: "2026-12-01", name: "Seen before", amount: "1", currency: "GEL", direction: "out"),
                ImportPartRow(row: -1, image: 1, date: "2026-12-01", name: "New", amount: "2", currency: "GEL", direction: "out")
            ],
            subscriptions: [
                ImportPartSubscription(name: "Meta Verified", amount: "10.49", currency: "USD", cycle: "monthly", nextDate: "2026-12-12", active: true),
                ImportPartSubscription(name: "CapCut", amount: "", currency: "", cycle: "", nextDate: "", active: false)
            ]
        )
        let drafts = builder.drafts(parts: [(previous, ImportPartAnswer()), (overlap, answer)], sources: sources(1), existing: .init())
        
        #expect(drafts.contains { $0.spend?.note == "New" })
        #expect(!drafts.contains { $0.spend?.note == "Seen before" })
        let alone = builder.drafts(parts: [(overlap, answer)], sources: sources(1), existing: .init())
        #expect(alone.contains { $0.spend?.note == "Seen before" })
        let meta = drafts.first { $0.payment?.name == "Meta Verified" }
        #expect(meta?.payment?.firstBillDate == calendar.date(from: DateComponents(year: 2026, month: 12, day: 12)))
        #expect(meta?.payment?.cycle == .monthly)
        #expect(meta?.isIncluded == true)
        let capcut = drafts.first { $0.payment?.name == "CapCut" }
        #expect(capcut?.exclusion == .ended)
        #expect(capcut?.marks == [.amount, .cycle, .date])
    }
    
    @Test func likeThisCountsMatchTheOldFoldingPerKind() {
        let drafts = [
            draft(.spending, "Café Nero"),
            draft(.spending, "CAFE NERO 24"),
            draft(.spending, "cafe-nero!"),
            draft(.income, "Cafe Nero"),
            draft(.spending, "24/7"),
            ImportDraft(id: UUID(), file: 0, payment: Fixture.payment(name: "Cafe Nero"), isIncluded: true, marks: [])
        ]
        let counts = ImportReviewBuilder.likeThisCounts(of: drafts)
        let found = drafts.map { item in ImportReviewBuilder.likeThisKey(of: item).flatMap { counts[$0] } ?? 0 }
        
        #expect(found == [3, 3, 3, 1, 0, 0])
        #expect(found == drafts.map { oldCount(of: $0, in: drafts) })
        #expect(ImportReviewBuilder.likeThisKey(of: drafts[4]) == nil)
        #expect(ImportReviewBuilder.likeThisKey(of: drafts[5]) == nil)
    }
    
    // MARK: - Retry
    
    @Test func rowsExplainedByARetriedPartAreSwitchedOff() {
        let failed = textPart(file: 0, rows: [1, 2, 3])
        let read = textPart(file: 1, rows: [1, 2, 3])
        let first = ImportPartAnswer(transactions: [
            row(1, "2026-12-02", "From card", "500", "GEL", "in", kind: "transfer_in"),
            row(2, "2026-12-05", "Zara refund", "80", "GEL", "in", kind: "refund"),
            row(3, "2026-12-03", "Bolt", "7", "GEL", "out")
        ])
        let second = ImportPartAnswer(transactions: [
            row(1, "2026-12-01", "To savings", "500", "GEL", "out", kind: "transfer_out"),
            row(2, "2026-12-02", "Zara", "80", "GEL", "out"),
            row(3, "2026-12-03", "Bolt", "7", "GEL", "out")
        ])
        let before = builder.drafts(parts: [(read, second)], sources: sources(2), existing: .init())
        let built = builder.drafts(parts: [(failed, first), (read, second)], sources: sources(2), existing: .init())
        let merged = ImportReviewBuilder.merged(built, with: before)
        let reread = merged.filter { $0.file == 1 }
        
        #expect(before.count == 3)
        #expect(before.allSatisfy { $0.isIncluded })
        #expect(reread.first { $0.spend?.note == "To savings" }?.exclusion == .ownTransfer)
        #expect(reread.first { $0.spend?.note == "Zara" }?.exclusion == .refunded)
        #expect(reread.first { $0.spend?.note == "Bolt" }?.exclusion == .duplicate)
        #expect(reread.allSatisfy { !$0.isIncluded })
        #expect(merged.filter { $0.isIncluded }.map { "\($0.file) \($0.spend?.note ?? "")" } == ["0 Bolt"])
    }
    
    @Test func choicesMadeByHandSurviveARetry() throws {
        let failed = textPart(file: 0, rows: [1])
        let read = textPart(file: 0, rows: [2, 3, 4])
        let first = ImportPartAnswer(transactions: [row(1, "2026-12-01", "Taxi", "9", "GEL", "out")])
        let second = ImportPartAnswer(transactions: [
            row(2, "2026-12-02", "Coffee", "5", "GEL", "out"),
            row(3, "2026-12-03", "Shop", "10", "GEL", "out", pending: true),
            row(4, "2026-12-04", "Wolt", "25", "XXX", "out")
        ])
        let unknown = [0: ImportReviewBuilder.Source(index: 0, hash: "file", statement: AIStatement())]
        var before = builder.drafts(parts: [(read, second)], sources: unknown, existing: .init())
        let coffee = try #require(before.firstIndex { $0.spend?.note == "Coffee" })
        let shop = try #require(before.firstIndex { $0.spend?.note == "Shop" })
        let wolt = try #require(before.firstIndex { $0.spend?.note == "Wolt" })
        before[coffee].isIncluded = false
        before[shop].isIncluded = true
        before[wolt].spend?.categoryID = cafe
        before[wolt].spend?.currencyCode = "USD"
        before[wolt].marks = []
        
        let built = builder.drafts(parts: [(failed, first), (read, second)], sources: unknown, existing: .init())
        let merged = ImportReviewBuilder.merged(built, with: before)
        let changed = merged.first { $0.spend?.note == "Wolt" }
        
        #expect(merged.count == 4)
        #expect(merged.first { $0.spend?.note == "Coffee" }?.isIncluded == false)
        #expect(merged.first { $0.spend?.note == "Shop" }?.isIncluded == true)
        #expect(merged.first { $0.spend?.note == "Shop" }?.exclusion == .pending)
        #expect(merged.first { $0.spend?.note == "Taxi" }?.isIncluded == true)
        #expect(changed?.isIncluded == true)
        #expect(changed?.spend?.categoryID == cafe)
        #expect(changed?.spend?.currencyCode == "USD")
        #expect(changed?.marks == [])
    }
    
    @Test func aRowSavedThroughItsFormStaysOutAfterARetry() throws {
        let answer = ImportPartAnswer(subscriptions: [
            ImportPartSubscription(name: "Netflix", amount: "9.99", currency: "USD", cycle: "monthly", nextDate: "2026-12-20", active: true)
        ])
        var before = builder.drafts(parts: [(textPart(file: 0, rows: []), answer)], sources: sources(1), existing: .init())
        var saved = try #require(before.first?.payment)
        saved.name = "Netflix Family"
        before[0].exclusion = .inApp(nil)
        before[0].isIncluded = false
        
        let built = builder.drafts(parts: [(textPart(file: 0, rows: []), answer)], sources: sources(1), existing: .init(payments: [saved]))
        let merged = ImportReviewBuilder.merged(built, with: before)
        
        #expect(merged.map(\.exclusion) == [.inApp(nil)])
        #expect(merged.map(\.isIncluded) == [false])
    }
    
    @Test func aRetryFreesTheRowThatOnlyLookedStored() throws {
        let coffeeDay = try #require(calendar.date(fromDay: "2026-12-02"))
        let nextDay = try #require(calendar.date(fromDay: "2026-12-03"))
        let failed = textPart(file: 0, rows: [1])
        let read = textPart(file: 0, rows: [2])
        let first = ImportPartAnswer(transactions: [row(1, "2026-12-02", "Coffee", "5", "GEL", "out")])
        let second = ImportPartAnswer(transactions: [row(2, "2026-12-03", "Coffee", "5", "GEL", "out")])
        let stored = Spend(kind: .spending, amount: 5, currencyCode: "GEL", day: coffeeDay, note: "Coffee")
        let before = builder.drafts(parts: [(read, second)], sources: sources(1), existing: .init(spends: [stored]))
        let built = builder.drafts(parts: [(failed, first), (read, second)], sources: sources(1), existing: .init(spends: [stored]))
        let merged = ImportReviewBuilder.merged(built, with: before)
        
        #expect(before.map(\.exclusion) == [.inApp(nil)])
        #expect(merged.first { $0.spend?.day == coffeeDay }?.exclusion == .inApp(nil))
        #expect(merged.filter(\.isIncluded).compactMap { $0.spend?.day } == [nextDay])
    }
    
    // MARK: - Balance
    
    @Test func draftsCarryTheReviewDayAsTheirImportDay() {
        let answer = ImportPartAnswer(
            transactions: [row(1, "2026-12-02", "Lunch place", "12", "GEL", "out"), row(2, "2026-12-03", "Salary", "900", "GEL", "in")],
            subscriptions: [ImportPartSubscription(name: "Netflix", amount: "9.99", currency: "USD", cycle: "monthly", nextDate: "2026-12-20", active: true)]
        )
        let drafts = builder.drafts(parts: [(textPart(file: 0, rows: [1, 2]), answer)], sources: sources(1), existing: .init())
        
        #expect(drafts.count == 3)
        #expect(drafts.compactMap { $0.spend?.importDay ?? $0.payment?.importDay } == ["2026-12-09", "2026-12-09", "2026-12-09"])
    }
    
    @Test func aRowThatKeptMoneyAfterItsDeletionComesBackUnderAnotherID() throws {
        let answer = ImportPartAnswer(
            transactions: [row(1, "2026-12-02", "Lunch place", "12", "GEL", "out")],
            subscriptions: [ImportPartSubscription(name: "Netflix", amount: "9.99", currency: "USD", cycle: "monthly", nextDate: "2026-12-20", active: true)]
        )
        let part = textPart(file: 0, rows: [1])
        let first = builder.drafts(parts: [(part, answer)], sources: sources(1), existing: .init())
        let lunch = try #require(first.first { $0.spend != nil }?.spend)
        let netflix = try #require(first.first { $0.payment != nil }?.payment)
        let kept: Set<UUID> = [lunch.id, netflix.id]
        let again = builder.drafts(parts: [(part, answer)], sources: sources(1), existing: .init(keptIDs: kept))
        let twice = builder.drafts(parts: [(part, answer)], sources: sources(1), existing: .init(keptIDs: kept.union(kept.map { UUID.importedAgain($0) })))
        let back = builder.drafts(parts: [(part, answer)], sources: sources(1), existing: .init(spends: [lunch], payments: [netflix], keptIDs: kept))
        
        #expect(Set(again.map(\.id)) == Set(kept.map { UUID.importedAgain($0) }))
        #expect(again.allSatisfy { $0.id == ($0.spend?.id ?? $0.payment?.id) && $0.isIncluded })
        #expect(Set(twice.map(\.id)) == Set(kept.map { UUID.importedAgain(UUID.importedAgain($0)) }))
        #expect(Set(back.map(\.id)) == kept)
        #expect(back.allSatisfy { !$0.isIncluded })
    }
    
    // MARK: - Helpers
    
    private func draft(_ kind: JournalKind, _ note: String) -> ImportDraft {
        ImportDraft(id: UUID(), file: 0, spend: Spend(kind: kind, amount: 10, currencyCode: "GEL", note: note), isIncluded: true, marks: [])
    }
    
    private func oldCount(of draft: ImportDraft, in drafts: [ImportDraft]) -> Int {
        guard let spend = draft.spend else { return 0 }
        let key = folded(spend.note)
        guard !key.isEmpty else { return 0 }
        return drafts.filter { $0.spend?.kind == spend.kind && folded($0.spend?.note ?? "") == key }.count
    }
    
    private func folded(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).filter { $0.isLetter }
    }
    
    private func sources(_ count: Int) -> [Int: ImportReviewBuilder.Source] {
        Dictionary(uniqueKeysWithValues: (0..<count).map { ($0, ImportReviewBuilder.Source(index: $0, hash: "file\($0)", statement: AIStatement(currency: "GEL"))) })
    }
    
    private func textPart(file: Int, rows: Set<Int>) -> ImportPart {
        ImportPart(id: UUID(), file: file, pages: 1, text: "", images: [], rows: rows, expected: rows.count, overlapsPrevious: false, span: 1...max(rows.max() ?? 1, 1))
    }
    
    private func row(
        _ number: Int,
        _ date: String,
        _ name: String,
        _ amount: String,
        _ currency: String,
        _ direction: String,
        kind: String = "purchase",
        pending: Bool = false,
        category: Int = -1
    ) -> ImportPartRow {
        ImportPartRow(row: number, image: -1, date: date, name: name, amount: amount, currency: currency, direction: direction, kind: kind, pending: pending, category: category)
    }
}
