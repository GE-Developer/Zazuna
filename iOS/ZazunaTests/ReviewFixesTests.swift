//
//  ReviewFixesTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct PaidTodayTests {
    private let afternoon = Fixture.day("2026-03-10").addingTimeInterval(15 * 3600)
    
    private func bill(paidToday: Bool) -> Payment {
        var bill = Fixture.payment(name: "Электричество", kind: .expense, amount: 3_000, first: "2026-01-10")
        
        if paidToday {
            bill.setPaidAmount(3_200, on: Fixture.day("2026-03-10"))
        }
        
        return bill
    }
    
    private func due(_ payment: Payment, on day: String, paid: Bool) -> PaymentDue {
        PaymentDue(
            paymentID: payment.id,
            name: payment.name,
            amount: 3_000,
            currencyCode: "RUB",
            baseAmount: 3_000,
            day: day,
            isPaid: paid,
            colorHex: nil,
            iconValue: nil
        )
    }
    
    @Test func settledEndMovesToTomorrowOnlyWithAnAmountForToday() {
        #expect(bill(paidToday: false).settledEnd(today: afternoon) == Fixture.day("2026-03-10"))
        #expect(bill(paidToday: true).settledEnd(today: afternoon) == Fixture.day("2026-03-11"))
    }
    
    @MainActor
    @Test func paidTodayRowShowsTheNextCharge() {
        let factory = PaymentItemFactory()
        
        #expect(factory.item(for: bill(paidToday: false), today: afternoon).dueDate == Fixture.day("2026-03-10"))
        #expect(factory.item(for: bill(paidToday: true), today: afternoon).dueDate == Fixture.day("2026-04-10"))
    }
    
    @Test func widgetLeavesAPaymentPaidTodayOutOfWhatIsLeft() {
        let payment = bill(paidToday: true)
        let schedule = WidgetSchedule(
            today: afternoon,
            baseCode: "RUB",
            dues: [due(payment, on: "2026-03-10", paid: true), due(payment, on: "2026-03-25", paid: false)]
        )
        let left = Decimal(3_000)
        
        #expect(schedule.upcoming.map(\.day) == ["2026-03-25"])
        #expect(schedule.monthProgress.left.amount == left)
        #expect(schedule.monthProgress.paidCount == 1)
        #expect(schedule.monthProgress.totalCount == 2)
    }
    
    @Test func widgetSnapshotMarksOnlyPaidDays() {
        let payment = bill(paidToday: true)
        let source = WidgetSource(
            payments: [payment],
            isPremium: true,
            premiumUntil: nil,
            languageID: "ru",
            accentColor: .hamster,
            baseCode: "RUB",
            rates: nil,
            spends: nil
        )
        let dues = WidgetSnapshotBuilder().snapshot(of: source, now: afternoon).dues
        
        #expect(dues.first { $0.day == "2026-03-10" }?.isPaid == true)
        #expect(dues.first { $0.day == "2026-04-10" }?.isPaid == false)
    }
    
    @Test func historyCountsPastChargesWithoutAnAmount() {
        var bill = Fixture.payment(kind: .expense, amount: nil, first: "2026-01-10")
        bill.setPaidAmount(3_000, on: Fixture.day("2026-02-10"))
        let history = PaymentHistoryCalculator().history(of: bill, today: afternoon)
        let total = Decimal(3_000)
        
        #expect(history.totalSpent == total)
        #expect(history.unpricedCount == 1)
    }
    
    @Test func paymentDueTodayCanBeMarkedAllDayLong() {
        let recurrence = RecurrenceCalculator(calendar: Fixture.calendar)
        let payment = Fixture.payment(first: "2026-10-28")
        let morning = Fixture.day("2026-11-28")
        let night = morning.addingTimeInterval(86_399)
        let fresh = Fixture.payment(first: "2026-11-28")
        
        #expect(recurrence.latestDueDate(for: payment, today: morning) == morning)
        #expect(recurrence.latestDueDate(for: payment, today: night) == morning)
        #expect(recurrence.latestDueDate(for: fresh, today: morning) == morning)
        #expect(recurrence.latestDueDate(for: Fixture.payment(first: "2026-11-29"), today: night) == nil)
    }
    
    @MainActor
    @Test func markedTodayMovesFromStillToPayToBilledWithTheTypedAmount() {
        let totals = TotalsCalculator(calendar: Fixture.calendar)
        var payment = Fixture.payment(amount: 100, first: "2026-10-28")
        let today = Fixture.day("2026-11-28").addingTimeInterval(3_600 * 15)
        let unmarkedLeft = totals.summary(of: [payment], mode: .stillToPay, period: .month, today: today, convert: Fixture.sameCurrency).amount
        let unmarkedBilled = totals.summary(of: [payment], mode: .billedSoFar, period: .month, today: today, convert: Fixture.sameCurrency).amount
        payment.setPaidAmount(120, on: Fixture.day("2026-11-28"))
        let left = totals.summary(of: [payment], mode: .stillToPay, period: .month, today: today, convert: Fixture.sameCurrency).amount
        let billed = totals.summary(of: [payment], mode: .billedSoFar, period: .month, today: today, convert: Fixture.sameCurrency).amount
        let price: Decimal = 100
        let paid: Decimal = 120
        let zero: Decimal = 0
        
        #expect(unmarkedLeft == price)
        #expect(unmarkedBilled == zero)
        #expect(left == zero)
        #expect(billed == paid)
    }
}

struct DueDayMoverTests {
    private let mover = DueDayMover(calendar: Fixture.calendar)
    
    @Test func paidAmountsFollowTheNewDayWithinOneCycle() {
        var bill = Fixture.payment(kind: .expense, amount: nil, first: "2026-01-10")
        let amounts: [String: Decimal] = ["2026-09-10": 100, "2026-10-10": 200, "2026-11-10": 300]
        bill.firstBillDate = Fixture.day("2026-01-12")
        
        #expect(mover.moved(amounts, in: bill) == ["2026-09-12": 100, "2026-10-12": 200, "2026-11-12": 300])
    }
    
    @Test func farMovesKeepTheOldDaysInsteadOfGluingThem() {
        var bill = Fixture.payment(kind: .expense, amount: nil, first: "2026-01-10")
        let amounts: [String: Decimal] = ["2026-08-10": 100, "2026-11-10": 300]
        bill.firstBillDate = Fixture.day("2026-11-25")
        
        #expect(mover.moved(amounts, in: bill) == ["2026-08-10": 100, "2026-11-25": 300])
    }
    
    @Test func twoAmountsLandingOnOneDayKeepTheNearest() {
        var bill = Fixture.payment(kind: .expense, amount: nil, first: "2026-01-10")
        let amounts: [String: Decimal] = ["2026-01-10": 100, "2026-02-10": 200]
        bill.cycle = .quarterly
        bill.firstBillDate = Fixture.day("2026-02-01")
        
        #expect(mover.moved(amounts, in: bill) == ["2026-02-01": 200, "2026-01-10": 100])
    }
    
    @Test func pausesDoNotBlockAMove() {
        var bill = Fixture.payment(kind: .expense, amount: nil, first: "2026-01-10")
        bill.pauses = [PausePeriod(start: Fixture.day("2026-03-01"))]
        bill.isArchived = true
        bill.firstBillDate = Fixture.day("2026-01-11")
        
        #expect(mover.day(nearestTo: "2026-03-10", in: bill) == "2026-03-11")
    }
    
    @Test func moveToTheEndOfTheMonthKeepsEveryPaidAmount() {
        let recurrence = RecurrenceCalculator(calendar: Fixture.calendar)
        var bill = Fixture.payment(kind: .expense, amount: 100, first: "2026-01-31")
        bill.paidAmounts = ["2026-02-28": 90, "2026-04-30": 95, "2026-05-31": 99]
        bill.firstBillDate = Fixture.day("2026-01-30")
        let moved = mover.moved(bill.paidAmounts, in: bill)
        let due = Set(recurrence.dueDates(for: bill, from: Fixture.day("2026-01-01"), until: Fixture.day("2026-07-01")).map(Fixture.calendar.dayString))
        let values: [Decimal] = [90, 95, 99]
        
        #expect(moved.count == 3)
        #expect(Set(moved.keys).isSubset(of: due))
        #expect(moved.values.sorted() == values)
    }
    
    @Test func weeklyToMonthlyKeepsTheNearestPaidWeekOnTheNewDay() {
        var payment = Fixture.payment(amount: 10, cycle: .weekly, first: "2026-11-02")
        payment.paidAmounts = ["2026-11-02": 11, "2026-11-09": 12, "2026-11-16": 13]
        payment.cycle = .monthly
        let moved = mover.moved(payment.paidAmounts, in: payment)
        let first: Decimal = 11
        
        #expect(moved["2026-11-02"] == first)
        #expect(moved.count == 3)
    }
}

struct ExportFormulaTests {
    private let builder = CSVBuilder(locale: Locale(identifier: "en_US"))
    
    private func cells(_ values: [String]) -> String {
        String(builder.text(header: [], rows: [values]).dropFirst().split(separator: "\r\n").last ?? "")
    }
    
    @Test func formulaLikeTextIsNeutralized() {
        #expect(cells(["=SUM(A1)"]) == "'=SUM(A1)")
        #expect(cells(["+7 Телеком"]) == "'+7 Телеком")
        #expect(cells(["-x"]) == "'-x")
        #expect(cells(["@cmd"]) == "'@cmd")
    }
    
    @Test func numbersAndPlainTextStayAsTheyAre() {
        #expect(cells(["-12.5", "+7", "Netflix", "100"]) == "-12.5,+7,Netflix,100")
    }
    
    @Test func neutralizedValueIsStillQuotedWhenNeeded() {
        #expect(cells(["=A1,B1"]) == "\"'=A1,B1\"")
    }
    
    @MainActor
    @Test func everyExporterGoesThroughTheProtection() {
        let payment = Fixture.payment(name: "=HYPERLINK(1)")
        let spend = Fixture.record(.spending, 10, on: "2026-03-01", note: "@note")
        let payments = PaymentExporter().file(for: [payment], today: Fixture.day("2026-03-10")) { _ in nil }.text
        let spends = SpendExporter().file(for: [spend], kind: .spending, today: Fixture.day("2026-03-10"), baseCode: "RUB", baseAmount: { $0.amount }) { _ in nil }.text
        
        #expect(payments.contains("'=HYPERLINK(1)"))
        #expect(spends.contains("'@note"))
    }
}

@MainActor
struct MonthlyCostSortTests {
    private let sorter = PaymentSorter(calendar: Fixture.calendar)
    private let today = Fixture.day("2026-03-10")
    
    private func item(_ name: String, _ amount: Decimal?, _ cycle: BillingCycle) -> PaymentItem {
        PaymentItem(payment: Fixture.payment(name: name, amount: amount, cycle: cycle), amount: .unpriced, dueDate: nil, duePeriod: nil)
    }
    
    @Test func costSortsUseTheMonthlyAverageLikeTheTotals() {
        let items = [item("Год", 3_000, .yearly), item("Месяц", 1_000, .monthly), item("Неделя", 300, .weekly), item("Счёт", nil, .monthly)]
        let names = { (sort: PaymentSort) in
            sorter.sorted(items, by: sort, today: today, convert: Fixture.sameCurrency).map(\.payment.name)
        }
        
        #expect(names(.highestCost) == ["Неделя", "Месяц", "Год", "Счёт"])
        #expect(names(.lowestCost) == ["Год", "Месяц", "Неделя", "Счёт"])
    }
    
    @Test func paymentWithoutARateGoesLast() {
        let items = [item("Доллары", 1, .monthly), item("Рубли", 10, .yearly)]
        let rublesOnly: TotalsCalculator.Conversion = { amount, code in code == "RUB" ? amount : nil }
        var foreign = items[0].payment
        foreign.currencyCode = "USD"
        let priced = [PaymentItem(payment: foreign, amount: .unpriced, dueDate: nil, duePeriod: nil), items[1]]
        
        #expect(sorter.sorted(priced, by: .highestCost, today: today, convert: rublesOnly).map(\.payment.name) == ["Рубли", "Доллары"])
    }
}

struct CarriedIncomeTests {
    private let schedule = IncomeScheduleCalculator(calendar: Fixture.calendar)
    
    private func received(_ plan: IncomePlan, _ day: String, on receiptDay: String) -> Spend {
        Fixture.record(.income, 90_000, on: receiptDay, plan: plan, planDay: day, planAmount: plan.amount)
    }
    
    @Test func lastMonthsIncomeWaitsUntilTheNextOneOfTheSameSource() {
        let salary = Fixture.plan(first: "2026-01-30")
        
        #expect(schedule.expected(of: [salary], received: [], today: Fixture.day("2026-12-29")).map(\.day) == ["2026-11-30", "2026-12-30"])
        #expect(schedule.expected(of: [salary], received: [], today: Fixture.day("2026-12-30")).map(\.day) == ["2026-12-30"])
    }
    
    @Test func receiptRecordedThisMonthClosesLastMonthsDay() {
        let salary = Fixture.plan(first: "2026-01-30")
        let late = received(salary, "2026-11-30", on: "2026-12-01")
        let today = Fixture.day("2026-12-02")
        
        #expect(schedule.expected(of: [salary], received: [late], today: today).map(\.day) == ["2026-12-30"])
        #expect(schedule.history(of: salary, received: [late], today: today).first { $0.date == Fixture.day("2026-11-30") }?.status == .received)
    }
    
    @Test func weeklyIncomeCarriesOnlyItsLastDay() {
        let tips = Fixture.plan("Чаевые", amount: nil, cycle: .weekly, first: "2026-10-05")
        let expected = schedule.expected(of: [tips], received: [], today: Fixture.day("2026-11-01")).map(\.day)
        
        #expect(expected.first == "2026-10-26")
        #expect(!expected.contains("2026-10-19"))
    }
    
    @Test func olderUnmarkedDaysAreShownAsNotMarked() {
        let salary = Fixture.plan(first: "2026-08-05")
        let history = schedule.history(of: salary, received: [received(salary, "2026-09-05", on: "2026-09-05")], today: Fixture.day("2026-11-27"))
        
        #expect(history.map(\.status) == [.expected, .expected, .missed, .received, .missed])
        #expect(history.filter { $0.status == .missed }.map(\.date) == Fixture.days("2026-10-05", "2026-08-05"))
    }
    
    @Test func unmarkedIncomeStaysExpectedUntilTheNextOneArrives() {
        let salary = Fixture.plan(first: "2026-09-05")
        let receipts = [received(salary, "2026-09-05", on: "2026-09-05")]
        
        #expect(schedule.expected(of: [salary], received: receipts, today: Fixture.day("2026-11-03")).map(\.day) == ["2026-10-05", "2026-11-05"])
        #expect(schedule.expected(of: [salary], received: receipts, today: Fixture.day("2026-11-05")).map(\.day) == ["2026-11-05"])
    }
    
    @Test func quarterlyIncomeFromAnEarlierMonthIsStillExpected() {
        let rent = Fixture.plan("Аренда", amount: 30_000, cycle: .quarterly, first: "2026-09-15")
        
        #expect(schedule.expected(of: [rent], received: [], today: Fixture.day("2026-11-28")).map(\.day) == ["2026-09-15"])
    }
}

@MainActor
struct ReviewStoreTests {
    private let stack = memoryStack()
    
    @Test func assetsAreReadAgainAfterATimeZoneChange() throws {
        let store = AssetStore(stack: stack)
        let asset = Asset(name: "Вклад", amount: 1_000, currencyCode: "RUB", category: .deposits)
        try store.save(asset)
        let entity = try #require(try stack.first(AssetEntity.self, id: asset.id))
        entity.name = "Счёт"
        try stack.save()
        
        NotificationCenter.default.post(name: .NSSystemTimeZoneDidChange, object: nil)
        
        #expect(store.asset(id: asset.id)?.name == "Счёт")
    }
    
    @Test func timeZoneChangeIsAnnouncedAfterTheStoresAreRead() throws {
        let store = PaymentStore(stack: stack)
        let revision = TimeZoneObserver.shared.revision
        
        NotificationCenter.default.post(name: .NSSystemTimeZoneDidChange, object: nil)
        
        #expect(TimeZoneObserver.shared.revision == revision + 1)
        #expect(store.payments.isEmpty)
    }
    
    @Test func monthMenuKeepsTheChosenMonthAfterItsLastRecordIsGone() throws {
        let store = SpendStore(stack: stack)
        let october = Fixture.day("2026-10-01")
        let november = Fixture.day("2026-11-01")
        let record = Fixture.record(.spending, 10, on: "2026-10-05")
        try store.save(record)
        try store.delete(record)
        
        #expect(store.months(including: [november, october]) == [november, october])
    }
    
    @Test func movedReceiptsChangeOnlyTheirPlannedDay() throws {
        let incomes = SpendStore(stack: stack, kind: .income)
        let plans = IncomePlanStore(stack: stack, incomes: incomes)
        let plan = Fixture.plan(first: "2026-09-05")
        try plans.save(plan)
        var receipt = Fixture.record(.income, 90_000, on: "2026-11-06", note: "Зарплата", plan: plan, planDay: "2026-11-05", planAmount: 90_000)
        try incomes.save(receipt)
        let saves = incomes.saveCount
        receipt.planDay = "2026-11-10"
        try incomes.move([receipt])
        
        #expect(incomes.spend(id: receipt.id) == receipt)
        #expect(incomes.saveCount == saves)
        #expect(incomes.lastAdded?.planDay == "2026-11-05")
    }
}
