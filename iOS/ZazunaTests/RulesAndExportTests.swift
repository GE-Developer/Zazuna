//
//  RulesAndExportTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct PremiumRulesTests {
    @Test func freeVersionShowsOnlyTheFirstItems() {
        #expect(PremiumRules.available([1, 2, 3, 4], limit: PremiumRules.freePayments, isPremium: false) == [1, 2])
        #expect(PremiumRules.available([1, 2, 3, 4], limit: PremiumRules.freePayments, isPremium: true) == [1, 2, 3, 4])
    }
    
    @Test func addingIsLimitedWithoutPremium() {
        #expect(PremiumRules.canAddPayment(to: 1, isPremium: false))
        #expect(!PremiumRules.canAddPayment(to: 2, isPremium: false))
        #expect(PremiumRules.canAddPayment(to: 100, isPremium: true))
        #expect(PremiumRules.canAddAsset(to: 0, isPremium: false))
        #expect(!PremiumRules.canAddAsset(to: 1, isPremium: false))
        #expect(PremiumRules.canAddAsset(to: 100, isPremium: true))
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

@MainActor
struct PaymentSorterTests {
    private let sorter = PaymentSorter()
    
    private func item(_ name: String, amount: Decimal? = 10, order: Int = 0, due: String? = nil, first: String = "2026-01-15") -> PaymentItem {
        var payment = Fixture.payment(name: name, amount: amount, first: first)
        payment.sortOrder = order
        return PaymentItem(payment: payment, amount: .unpriced, dueDate: due.map(Fixture.day), duePeriod: nil)
    }
    
    private func names(_ items: [PaymentItem], by sort: PaymentSort) -> [String] {
        sorter.sorted(items, by: sort, today: Fixture.day("2026-03-10"), convert: Fixture.sameCurrency).map(\.payment.name)
    }
    
    @Test func nameSortIgnoresCase() {
        #expect(names([item("b"), item("A"), item("c")], by: .name) == ["A", "b", "c"])
    }
    
    @Test func costSortsPutUnpricedLast() {
        let items = [item("Low", amount: 10), item("None", amount: nil), item("High", amount: 30)]
        
        #expect(names(items, by: .highestCost) == ["High", "Low", "None"])
        #expect(names(items, by: .lowestCost) == ["Low", "High", "None"])
    }
    
    @Test func customSortFollowsTheManualOrder() {
        #expect(names([item("a", order: 2), item("b", order: 0), item("c", order: 1)], by: .custom) == ["b", "c", "a"])
    }
    
    @Test func dueDateSortPutsFinishedLast() {
        let items = [item("Later", due: "2026-04-01"), item("Done"), item("Soon", due: "2026-03-11")]
        
        #expect(names(items, by: .dueDate) == ["Soon", "Later", "Done"])
    }
    
    @Test func startDateSortUsesTheFirstBill() {
        let items = [item("New", first: "2026-03-01"), item("Old", first: "2025-01-01")]
        
        #expect(names(items, by: .startDate) == ["Old", "New"])
    }
}

@MainActor
struct QAPaymentExportTests {
    private let exporter = PaymentExporter()
    private let today = Fixture.day("2026-03-10")
    
    private func rows(_ payments: [Payment]) -> [String] {
        let text = exporter.file(for: payments, today: today) { _ in nil }.text
        return Array(text.dropFirst().components(separatedBy: "\r\n").dropFirst().dropLast())
    }
    
    @Test func finishedPaymentIsNotExportedAsActive() {
        let finished = Fixture.payment(name: "Кредит", kind: .expense, first: "2025-01-10", last: "2026-01-10")
        let row = rows([finished])[0]
        
        #expect(!row.hasSuffix("Export.active"))
    }
    
    @Test func pausedPaymentIsExportedWithoutANextDate() {
        var paused = Fixture.payment(name: "Spotify", first: "2026-01-10")
        paused.togglePause(today: Fixture.day("2026-02-20"))
        let row = rows([paused])[0]
        
        #expect(row.hasSuffix("Export.inactive"))
        #expect(!row.contains("2026-03-10"))
        #expect(row.contains("2026-01-10"))
    }
    
    @Test func activePaymentHasItsNextDateAndEscapedName() {
        let payment = Fixture.payment(name: "Say \"hi\"; ok, fine", amount: Decimal(string: "9.99"), first: "2026-01-10")
        let row = rows([payment])[0]
        
        #expect(row.contains("\"Say \"\"hi\"\"; ok, fine\""))
        #expect(row.contains("2026-03-10"))
        #expect(row.contains("9.99") || row.contains("9,99"))
        #expect(row.hasSuffix("Export.active"))
    }
    
    @Test func paymentWithoutAmountHasAnEmptyAmount() {
        let row = rows([Fixture.payment(name: "Счёт", amount: nil)])[0]
        
        #expect(row.contains("Счёт,,RUB") || row.contains("Счёт;;RUB"))
    }
}

struct QAReminderPlannerTests {
    private let planner = ReminderPlanner()
    
    private func payment(_ name: String = "Netflix", cycle: BillingCycle = .monthly, first: String = "2026-03-15", last: String? = nil, reminder: ReminderOffset) -> Payment {
        var payment = Fixture.payment(name: name, cycle: cycle, first: first, last: last)
        payment.reminder = reminder
        return payment
    }
    
    private func at(_ day: String, hour: Int) -> Date {
        Fixture.day(day).addingTimeInterval(Double(hour) * 3600)
    }
    
    @Test func offsetsFireAtNineBeforeTheDueDay() {
        let now = at("2026-03-01", hour: 12)
        
        for (offset, day) in [(ReminderOffset.sameDay, "2026-03-15"), (.oneDay, "2026-03-14"), (.threeDays, "2026-03-12"), (.oneWeek, "2026-03-08")] {
            let first = planner.reminders(for: [payment(reminder: offset)], now: now).first
            #expect(first?.fireDate == at(day, hour: 9))
            #expect(first?.dueDate == Fixture.day("2026-03-15"))
        }
    }
    
    @Test func reminderInThePastIsSkippedForTheNextCharge() {
        let late = planner.reminders(for: [payment(reminder: .sameDay)], now: at("2026-03-15", hour: 10)).first
        let early = planner.reminders(for: [payment(reminder: .sameDay)], now: at("2026-03-15", hour: 8)).first
        
        #expect(late?.dueDate == Fixture.day("2026-04-15"))
        #expect(early?.fireDate == at("2026-03-15", hour: 9))
        #expect(early?.isOnDueDay == true)
    }
    
    @Test func pausedNoneAndFinishedPaymentsGetNoReminders() {
        var paused = payment(reminder: .oneDay)
        paused.togglePause(today: Fixture.day("2026-03-01"))
        let finished = payment(first: "2025-01-15", last: "2026-02-15", reminder: .oneDay)
        let silent = payment(reminder: .none)
        
        #expect(planner.reminders(for: [paused, finished, silent], now: at("2026-03-01", hour: 12)).isEmpty)
    }
    
    @Test func resumedPaymentGetsRemindersAgain() {
        var payment = payment(reminder: .oneDay)
        payment.togglePause(today: Fixture.day("2026-02-01"))
        payment.togglePause(today: Fixture.day("2026-03-01"))
        
        #expect(planner.reminders(for: [payment], now: at("2026-03-01", hour: 12)).first?.dueDate == Fixture.day("2026-03-15"))
    }
    
    @Test func lastBillDateEndsTheReminders() {
        let loan = payment(first: "2026-03-15", last: "2026-05-15", reminder: .oneDay)
        
        #expect(planner.reminders(for: [loan], now: at("2026-03-01", hour: 12)).map(\.dueDate) == Fixture.days("2026-03-15", "2026-04-15", "2026-05-15"))
    }
    
    @Test func atMostSixtyEarliestRemindersAreKeptAcrossPayments() {
        let daily = payment("Daily", cycle: .daily, first: "2026-03-02", reminder: .sameDay)
        let monthly = payment("Monthly", first: "2026-03-20", reminder: .oneWeek)
        let reminders = planner.reminders(for: [daily, monthly], now: at("2026-03-01", hour: 12))
        
        #expect(reminders.count == 60)
        #expect(reminders.map(\.fireDate) == reminders.map(\.fireDate).sorted())
        #expect(reminders.contains { $0.payment.name == "Monthly" && $0.dueDate == Fixture.day("2026-03-20") })
        #expect(Set(reminders.map(\.id)).count == 60)
    }
    
    @Test func premiumEndCutsReminders() {
        let reminders = planner.reminders(for: [payment(reminder: .oneDay)], now: at("2026-03-01", hour: 12), until: Fixture.day("2026-05-01"))
        
        #expect(reminders.map(\.dueDate) == Fixture.days("2026-03-15", "2026-04-15"))
    }
}

struct DeepLinkQATests {
    @Test func paymentLinkRoundTripsAndAcceptsALowercasedID() throws {
        let id = UUID()
        let url = try #require(DeepLink.payment(id).url)
        let lowercased = try #require(URL(string: "zazuna://payment/\(id.uuidString.lowercased())"))
        
        #expect(DeepLink(url) == .payment(id))
        #expect(DeepLink(lowercased) == .payment(id))
    }
    
    @Test func everyLinkSurvivesItsURL() throws {
        let id = UUID()
        
        for link in [DeepLink.payment(id), .payments, .premium, .spend, .spends] {
            let url = try #require(link.url)
            #expect(DeepLink(url) == link, "\(url)")
        }
    }
    
    @Test func foreignOrBrokenURLsOpenNothing() throws {
        let urls = [
            "https://zazuna.app/payment/\(UUID().uuidString)",
            "zazuna://payment/not-a-uuid",
            "zazuna://payment",
            "zazuna://asset/\(UUID().uuidString)",
            "zazuna:",
            "other://spend"
        ]
        
        for text in urls {
            let url = try #require(URL(string: text))
            #expect(DeepLink(url) == nil, "\(text)")
        }
    }
    
    @Test func premiumProductsMatchTheStoreKitFile() throws {
        let file = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appending(path: "Zazuna.storekit")
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        let lifetime = (json["products"] as? [[String: Any]])?.compactMap { $0["productID"] as? String } ?? []
        let groups = json["subscriptionGroups"] as? [[String: Any]] ?? []
        let monthly = groups.flatMap { ($0["subscriptions"] as? [[String: Any]]) ?? [] }.compactMap { $0["productID"] as? String }
        
        #expect(lifetime == [PremiumProduct.lifetime.id])
        #expect(monthly == [PremiumProduct.monthly.id])
        #expect(Set(PremiumProduct.allCases.map(\.id)) == Set(lifetime + monthly))
    }
    
    @MainActor
    @Test func headerFooterKeepsNotesApartForOneLine() {
        let summary = CostSummary(excludedCount: 2, unpricedCount: 1)
        
        #expect(summary.footerNotes == [
            String(format: L10n("Payments.Cost.excluded"), 2),
            String(format: L10n("Payments.Cost.unpriced"), 1)
        ])
        #expect(summary.footerText == summary.footerNotes.joined(separator: "\n"))
        #expect(CostSummary().footerNotes.isEmpty)
        #expect(CostSummary().footerText == nil)
    }
    
    @Test func noTextUsesDotSeparators() throws {
        let file = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appending(path: "Zazuna/Resources/Localizable.xcstrings")
        let text = try String(contentsOf: file, encoding: .utf8)
        
        #expect(!text.contains(" · "))
        #expect(!text.contains("•"))
    }
    
    @Test func propertyListHasEveryLink() {
        let links: [Plist.Key] = [.developerLink, .termsOfUse, .privacyPolicy, .exchangeRatesURL, .exchangeRatesMirrorURL, .iconSearchURL]
        
        for key in links {
            #expect(URL(string: Plist.get(key))?.scheme == "https", "\(key.rawValue)")
        }
        
        #expect(PremiumProduct(productID: Plist.get(.monthlySubscription)) == .monthly)
        #expect(PremiumProduct(productID: "unknown") == nil)
    }
}

@MainActor
struct ExportFileTests {
    private let stack = CoreDataStack(storeURL: URL(fileURLWithPath: "/dev/null"))
    private let today = Fixture.day("2026-11-28")
    
    private var separator: Character {
        (Locale.current.decimalSeparator ?? ".") == "," ? ";" : ","
    }
    
    private func lines(_ file: CSVFile) -> [String] {
        file.text.dropFirst().split(separator: "\r\n", omittingEmptySubsequences: false).map(String.init).filter { !$0.isEmpty }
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
        SpendExporter().file(for: spends, kind: kind, today: today, baseCode: "RUB", baseAmount: { $0.amount }, category: { _ in nil })
    }
    
    @Test func everyCountOnTheScreenIsTheNumberOfRowsInItsFile() throws {
        let payments = PaymentStore(stack: stack)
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
        
        #expect(lines(paymentFile).count - 1 == payments.payments.count)
        #expect(lines(spendFile).count - 1 == spends.allSpends().count)
        #expect(lines(incomeFile).count - 1 == incomes.allSpends().count)
        #expect(lines(spendFile).dropFirst().map { String($0.prefix(10)) } == ["2025-12-31", "2026-10-01", "2026-11-01"])
        #expect(ExportSection.allCases == [.payments, .spends, .income, .goals])
        #expect(paymentFile.name == builder.fileName(ExportSection.payments.title, today: today))
        #expect(spendFile.name == builder.fileName(ExportSection.spends.title, today: today))
        #expect(incomeFile.name == builder.fileName(ExportSection.income.title, today: today))
    }
    
    @Test func pausedEndedAndActivePaymentsCarryTheirStatus() throws {
        var paused = Fixture.payment(name: "Пауза", first: "2026-01-15")
        paused.togglePause(today: Fixture.day("2026-10-01"))
        let ended = Fixture.payment(name: "Конец", first: "2026-01-15", last: "2026-06-15")
        let endsToday = Fixture.payment(name: "Сегодня", first: "2026-01-28", last: "2026-11-28")
        let future = Fixture.payment(name: "Потом", first: "2027-01-10")
        let file = PaymentExporter().file(for: [paused, ended, endsToday, future], today: today) { _ in nil }
        let rows = lines(file).dropFirst().map { cells($0) }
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
    func formulasNeverReachTheSpreadsheet(name: String) throws {
        let payment = Fixture.payment(name: name, first: "2026-01-15")
        let note = Fixture.record(.spending, 10, on: "2026-11-01", note: name)
        let paymentRow = try #require(lines(PaymentExporter().file(for: [payment], today: today) { _ in nil }).last)
        let spendRow = try #require(lines(journalFile([note])).last)
        
        #expect(cells(paymentRow)[1] == "'" + name)
        #expect(cells(spendRow)[5] == "'" + name)
    }
    
    @Test(arguments: ["\t=1+1", "\r=1+1"])
    func formulasBehindATabOrReturnAreProtectedToo(name: String) throws {
        let note = Fixture.record(.spending, 10, on: "2026-11-01", note: name)
        let row = try #require(lines(journalFile([note])).last)
        
        #expect(cells(row)[5] == "'" + name)
    }
    
    @Test func negativeNumbersStayNumbers() {
        let builder = CSVBuilder(locale: Locale(identifier: "en_US"))
        let text = builder.text(header: ["a"], rows: [["-100"], ["+5.5"], ["-"], ["-1,000"]])
        
        #expect(text == "\u{FEFF}a\r\n-100\r\n+5.5\r\n'-\r\n\"-1,000\"\r\n")
    }
}
