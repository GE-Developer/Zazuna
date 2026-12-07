//
//  Fixture.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

@MainActor
func memoryStack() -> CoreDataStack {
    CoreDataStack(storeURL: URL(filePath: "/dev/null"))
}

enum Fixture {
    static let calendar = Calendar.zazuna
    
    static func sameCurrency(_ amount: Decimal, _ code: String) -> Decimal? {
        amount
    }
    
    @MainActor
    static func seededStack() -> CoreDataStack {
        CoreDataStack(storeURL: URL(filePath: "/dev/null"), upgrades: [.seedCategories])
    }
    
    @MainActor
    static func syncDevice(_ tag: Int64) throws -> CoreDataStack {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Sync \(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return CoreDataStack(storeURL: folder.appending(path: "Store.sqlite"), upgrades: DataUpgrade.allCases, clock: SyncClock(tag: tag))
    }
    
    static func day(_ text: String) -> Date {
        calendar.date(fromDay: text)!
    }
    
    static func days(_ texts: String...) -> [Date] {
        texts.map(day)
    }
    
    static func payment(
        name: String = "Netflix",
        kind: PaymentKind = .subscription,
        amount: Decimal? = 100,
        code: String = "RUB",
        cycle: BillingCycle = .monthly,
        first: String = "2026-01-15",
        last: String? = nil
    ) -> Payment {
        Payment(
            kind: kind,
            name: name,
            amount: amount,
            currencyCode: code,
            cycle: cycle,
            firstBillDate: day(first),
            lastBillDate: last.map(day)
        )
    }
    
    static func slice(_ id: String, _ amount: Decimal, title: String? = nil) -> ShareCalculator.Slice {
        (id: id, title: title ?? id, color: .category(index: 0), amount: amount)
    }
    
    static let rates = ExchangeRates(rates: ["USD": 1, "RUB": 90, "EUR": Decimal(string: "0.9")!], updatedAt: .now, nextUpdateAt: .now)
    
    static func exchange(_ amount: Decimal, _ source: String, _ target: String) -> Decimal? {
        rates.convert(amount, from: source, to: target)
    }
    
    static func noExchange(_ amount: Decimal, _ source: String, _ target: String) -> Decimal? {
        source == target ? amount : nil
    }
    
    static func plan(
        _ name: String = "Зарплата",
        amount: Decimal? = 90_000,
        code: String = "RUB",
        cycle: BillingCycle = .monthly,
        first: String = "2026-09-05",
        paused: String? = nil,
        skipped: Set<String> = [],
        order: Int = 0
    ) -> IncomePlan {
        IncomePlan(
            name: name,
            amount: amount,
            currencyCode: code,
            cycle: cycle,
            firstDate: day(first),
            isArchived: paused != nil,
            pauses: paused.map { [PausePeriod(start: day($0))] } ?? [],
            skippedDays: skipped,
            sortOrder: order
        )
    }
    
    static func record(
        _ kind: JournalKind,
        _ amount: Decimal = 100,
        on day: String = "2026-11-20",
        code: String = "RUB",
        note: String = "",
        categoryID: UUID? = nil,
        plan: IncomePlan? = nil,
        planDay: String? = nil,
        planAmount: Decimal? = nil
    ) -> Spend {
        Spend(
            kind: kind,
            amount: amount,
            currencyCode: code,
            day: Fixture.day(day),
            categoryID: categoryID,
            note: note,
            planID: plan?.id,
            planDay: planDay,
            planAmount: planAmount
        )
    }
    
    static func entry(
        _ kind: AssetEntryKind,
        _ amount: Decimal,
        on day: String = "2026-11-20",
        category: AssetEntryCategory = .other,
        code: String = "RUB",
        assetID: UUID = UUID(),
        minutesAgo: Double = 0
    ) -> AssetEntry {
        AssetEntry(
            assetID: assetID,
            kind: kind,
            category: category,
            amount: amount,
            currencyCode: code,
            day: Fixture.day(day),
            createdAt: Date(timeIntervalSinceNow: -minutesAgo * 60)
        )
    }
}

extension Payment {
    mutating func setPaidAmount(_ amount: Decimal?, on date: Date) {
        paidAmounts[Calendar.zazuna.dayString(from: date)] = amount
    }
}
