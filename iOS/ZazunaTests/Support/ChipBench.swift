//
//  ChipBench.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct ChipBench {
    let stack: CoreDataStack
    let categories: CategoryStore
    let payments: PaymentStore
    let assets: AssetStore
    
    static let today = Fixture.day("2026-11-29")
    static let otherTitle = "Прочее"
    
    var all: [Payment] {
        payments.payments + payments.lockedPayments
    }
    
    init() {
        stack = CoreDataStack(storeURL: URL(filePath: "/dev/null"), seedsCategories: true)
        categories = CategoryStore(stack: stack)
        payments = PaymentStore(stack: stack, purchases: Fixture.purchases())
        assets = AssetStore(stack: stack, purchases: Fixture.purchases())
    }
    
    func addSubscriptionsInFiveCategories() throws {
        try add("Netflix", 15, category: .entertainment)
        try add("Spotify", 12, category: .entertainment)
        try add("Notion Plus", 10, category: .productivity)
        try add("Dropbox Plus", 12, category: .cloud)
        try add("Strava", 12, category: .fitness)
        try add("The New York Times", 25, category: .lifestyle)
    }
    
    func addEssentialsInFiveCategories() throws {
        try add("Rent", 2_150, kind: .expense, category: .housing)
        try add("Electricity", 86, kind: .expense, category: .utilities)
        try add("Internet", 65, kind: .expense, category: .communication)
        try add("Phone Plan", 45, kind: .expense, category: .communication)
        try add("Health Insurance", 280, kind: .expense, category: .insurance)
        try add("Student Loan", 310, kind: .expense, category: .loans)
    }
    
    func addAssetsInSixCategories() throws {
        let assets: [(String, Decimal, AssetCategory)] = [
            ("Home", 420_000, .realEstate), ("Index Funds", 46_200, .securities), ("Tesla Model 3", 27_500, .vehicles),
            ("High-Yield Savings", 18_400, .deposits), ("Bitcoin", 9_800, .crypto), ("Euro Cash", 1_200, .cash)
        ]
        
        for (name, amount, category) in assets {
            try self.assets.save(Asset(name: name, amount: amount, currencyCode: "USD", category: category))
        }
    }
    
    func payment(_ name: String) throws -> Payment {
        try #require(all.first { $0.name == name })
    }
    
    func preset(_ preset: DefaultCategory) throws -> PaymentCategory {
        try #require(categories.category(for: preset))
    }
    
    @discardableResult
    func add(_ name: String, _ amount: Decimal?, kind: PaymentKind = .subscription, first: String = "2026-01-15", last: String? = nil, category: DefaultCategory? = nil) throws -> Payment {
        var payment = Fixture.payment(name: name, kind: kind, amount: amount, code: "USD", first: first, last: last)
        payment.categoryID = try category.map { try preset($0).id }
        try payments.save(payment)
        return payment
    }
    
    func move(_ name: String, to categoryID: UUID?) throws {
        var payment = try payment(name)
        payment.categoryID = categoryID
        try payments.save(payment)
    }
    
    func header(_ kind: PaymentKind = .subscription, mode: CostMode = .timeAdjusted) -> ShareGroup {
        let active = all.filter { $0.kind == kind && !$0.isArchived }
        let totals = TotalsCalculator(calendar: Fixture.calendar)
        let summary = { (list: [Payment]) in
            totals.summary(of: list, mode: mode, period: .month, today: Self.today, convert: Fixture.sameCurrency)
        }
        let slices: [ShareCalculator.Slice] = Dictionary(grouping: active) { categories.category(of: $0) }.map { category, list in
            (
                id: category?.id.uuidString ?? CostShare.otherID,
                title: category?.title ?? Self.otherTitle,
                color: ShareColor.category(index: category?.colorIndex),
                amount: summary(list).amount
            )
        }
        
        return ShareGroup(shares: ShareCalculator().shares(slices, otherTitle: Self.otherTitle), summary: summary(active))
    }
    
    func chipIDs(_ kind: PaymentKind = .subscription, mode: CostMode = .timeAdjusted) -> [String] {
        header(kind, mode: mode).shares.map(\.id)
    }
    
    func assetChips() -> [CostShare] {
        let values = AssetCalculator().values(of: assets.assets + assets.lockedAssets, convert: Fixture.sameCurrency)
        let slices: [ShareCalculator.Slice] = Dictionary(grouping: values, by: \.asset.category).map { category, values in
            (
                id: category == .other ? CostShare.otherID : category.id,
                title: category.title,
                color: ShareColor.asset(category),
                amount: values.reduce(0) { $0 + $1.amount }
            )
        }
        
        return ShareCalculator().shares(slices, otherTitle: AssetCategory.other.title)
    }
}
