//
//  Usage.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
struct Usage {
    let url: URL
    let stack: CoreDataStack
    let categories: CategoryStore
    let payments: PaymentStore
    let spends: SpendStore
    let incomes: SpendStore
    let plans: IncomePlanStore
    let assets: AssetStore
    let entries: AssetEntryStore
    let goals: GoalStore
    let moves: GoalMoveStore
    let goalService: GoalService
    let planService: IncomePlanService

    static let today = Fixture.day("2026-11-28")
    static let baseCode = "RUB"

    init(url: URL? = nil) throws {
        let url = try url ?? Self.newURL()
        self.url = url
        stack = CoreDataStack(storeURL: url, upgrades: DataUpgrade.allCases)
        categories = CategoryStore(stack: stack)
        payments = PaymentStore(stack: stack)
        spends = SpendStore(stack: stack)
        incomes = SpendStore(stack: stack, kind: .income)
        plans = IncomePlanStore(stack: stack, incomes: incomes)
        assets = AssetStore(stack: stack)
        entries = AssetEntryStore(stack: stack, assetStore: assets)
        goals = GoalStore(stack: stack)
        moves = GoalMoveStore(stack: stack, goalStore: goals, incomes: incomes)
        goalService = GoalService(incomes: incomes, goals: goals, moves: moves, exchange: Fixture.exchange)
        planService = IncomePlanService(plans: plans, incomes: incomes, calendar: Fixture.calendar, goals: goalService) {
            SpendCalculator().snapshot(of: $0, baseCode: Self.baseCode, convert: Self.toBase)
        }
    }

    static func toBase(_ amount: Decimal, _ code: String) -> Decimal? {
        code == baseCode ? amount : Fixture.rates.convert(amount, from: code, to: baseCode)
    }
    
    static func rounded(_ amount: Decimal) -> Decimal {
        var amount = amount
        var result = Decimal()
        NSDecimalRound(&result, &amount, 2, .plain)
        return result
    }

    static func newURL() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appending(path: "Usage.sqlite")
    }

    func month(_ day: String) -> FlowMonth? {
        let start = Fixture.calendar.dateInterval(of: .month, for: Fixture.day(day))?.start
        return history().first { $0.start == start }
    }

    func history() -> [FlowMonth] {
        CashflowCalculator(calendar: Fixture.calendar).months(
            payments: payments.payments,
            spends: spends.allSpends(),
            incomes: incomes.allSpends(),
            categories: categories.categories,
            today: Self.today,
            baseCode: Self.baseCode,
            convert: Self.toBase
        )
    }

    func spend(_ amount: Decimal, on day: String, code: String = "RUB", note: String = "", kind: JournalKind = .spending) throws -> Spend {
        let spend = SpendCalculator().snapshot(
            of: Fixture.record(kind, amount, on: day, code: code, note: note),
            baseCode: Self.baseCode,
            convert: Self.toBase
        )
        try (kind == .income ? incomes : spends).save(spend)
        return spend
    }

    func payment(_ name: String, _ amount: Decimal, kind: PaymentKind = .subscription, code: String = "RUB",
                 cycle: BillingCycle = .monthly, first: String, last: String? = nil, minutesAgo: Double = 0) throws -> Payment {
        var payment = Fixture.payment(name: name, kind: kind, amount: amount, code: code, cycle: cycle, first: first, last: last)
        payment.createdAt = Fixture.day("2026-01-01").addingTimeInterval(12 * 3_600 - minutesAgo * 60)
        try payments.save(payment)
        return payment
    }
}

@MainActor
enum CSV {
    static func rows(_ text: String) -> [[String]] {
        let body = text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text
        let separator: Character = body.prefix { $0 != "\r" }.contains(";") ? ";" : ","
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var isQuoted = false
        var characters = Array(body)[...]

        while let character = characters.popFirst() {
            if isQuoted {
                if character == "\"", characters.first == "\"" {
                    field.append("\"")
                    characters.removeFirst()
                } else if character == "\"" {
                    isQuoted = false
                } else {
                    field.append(character)
                }
            } else if character == "\"" {
                isQuoted = true
            } else if character == separator {
                row.append(field)
                field = ""
            } else if character == "\r\n" || character == "\n" {
                row.append(field)
                rows.append(row)
                row = []
                field = ""
            } else {
                field.append(character)
            }
        }

        return rows
    }
}
