//
//  UserTotalsTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct UserTotalsTests {
    private let today = Usage.today
    private let toDollars: TotalsCalculator.Conversion = { Fixture.rates.convert($0, from: $1, to: "USD") }

    private func snapshot(_ spend: Spend) -> Spend {
        SpendCalculator().snapshot(of: spend, baseCode: Usage.baseCode, convert: Usage.toBase)
    }

    @Test func everySourceLandsInTheRightMonth() throws {
        try withPremium {
            let usage = try Usage()
            _ = try usage.payment("Netflix", 799, first: "2026-01-15", minutesAgo: 3)
            _ = try usage.payment("Аренда", 45_000, kind: .expense, first: "2026-01-01", minutesAgo: 2)
            _ = try usage.payment("Журнал", 300, first: "2026-01-30", minutesAgo: 1)
            _ = try usage.spend(1_200, on: "2026-11-03")
            _ = try usage.spend(3_450, on: "2026-11-27")
            _ = try usage.spend(999, on: "2026-10-31")
            let salary = Fixture.plan("Зарплата", amount: 150_000, first: "2026-09-05")
            try usage.plans.save(salary)
            try usage.incomes.save(snapshot(Fixture.record(.income, 150_000, on: "2026-11-05", plan: salary, planDay: "2026-11-05", planAmount: 150_000)))
            _ = try usage.spend(5_000, on: "2026-11-20", kind: .income)

            let reopened = try usage.reopened()
            let november = try #require(reopened.month("2026-11-28"))
            let october = try #require(reopened.month("2026-10-15"))
            let novemberOutgoing: Decimal = 50_449
            let octoberOutgoing: Decimal = 47_098

            #expect(november.outgoing.amount == novemberOutgoing)
            #expect(november.income.amount == 155_000)
            #expect(october.outgoing.amount == octoberOutgoing)
            #expect(october.income.amount == 0)
        }
    }

    @Test func switchingTheBaseCurrencyKeepsEveryTotalInProportion() throws {
        try withPremium {
            let usage = try Usage()
            _ = try usage.payment("Netflix", 900, first: "2026-01-15", minutesAgo: 2)
            _ = try usage.payment("iCloud", 10, code: "USD", first: "2026-01-20", minutesAgo: 1)
            _ = try usage.spend(1_800, on: "2026-11-03")
            _ = try usage.spend(20, on: "2026-11-04", code: "USD")
            try usage.assets.save(Asset(name: "Вклад", amount: 90_000, currencyCode: "RUB", category: .deposits))
            try usage.assets.save(Asset(name: "Наличные", amount: 1_000, currencyCode: "USD", category: .cash))

            let reopened = try usage.reopened()
            let subscriptions = reopened.payments.payments.filter { $0.kind == .subscription }
            let totals = TotalsCalculator(calendar: Fixture.calendar)
            let november = reopened.spends.spends(inMonthOf: today)
            let cashflow = CashflowCalculator(calendar: Fixture.calendar)
            let dollarMonths = cashflow.months(
                payments: reopened.payments.payments,
                spends: reopened.spends.allSpends(),
                incomes: [],
                categories: reopened.categories.categories,
                today: today,
                baseCode: "USD",
                convert: toDollars
            )

            #expect(reopened.header(.subscription).amount == 1_800)
            #expect(totals.summary(of: subscriptions, mode: .timeAdjusted, period: .month, today: today, convert: toDollars).amount == 20)
            #expect(SpendCalculator().summary(of: november, baseCode: "RUB", convert: Usage.toBase).amount == 3_600)
            #expect(SpendCalculator().summary(of: november, baseCode: "USD", convert: toDollars).amount == 40)
            #expect(AssetCalculator().summary(of: reopened.assets.assets, convert: Usage.toBase).amount == 180_000)
            #expect(AssetCalculator().summary(of: reopened.assets.assets, convert: toDollars).amount == 2_000)
            #expect(try #require(reopened.month("2026-11-28")).outgoing.amount == 5_400)
            #expect(dollarMonths.last?.outgoing.amount == 60)
        }
    }

    @Test func missingRateIsCountedEverywhereButNothingIsDeleted() throws {
        try withPremium {
            let usage = try Usage()
            _ = try usage.payment("Местный сервис", 500, code: "XYZ", first: "2026-01-15", minutesAgo: 2)
            _ = try usage.payment("Netflix", 799, first: "2026-01-15", minutesAgo: 1)
            _ = try usage.spend(100, on: "2026-11-03", code: "XYZ")
            try usage.assets.save(Asset(name: "Монеты", amount: 7, currencyCode: "XYZ", category: .valuables))

            let reopened = try usage.reopened()
            let header = reopened.header(.subscription)
            let journal = SpendCalculator().summary(of: reopened.spends.allSpends(), baseCode: Usage.baseCode, convert: Usage.toBase)
            let assets = AssetCalculator().summary(of: reopened.assets.assets, convert: Usage.toBase)
            let november = try #require(reopened.month("2026-11-28"))

            #expect(header.amount == 799)
            #expect(header.excludedCount == 1)
            #expect(journal.amount == 0)
            #expect(journal.excludedCount == 1)
            #expect(assets.amount == 0)
            #expect(assets.excludedCount == 1)
            #expect(november.outgoing.amount == 799)
            #expect(!november.excluded.isEmpty)
            #expect(reopened.payments.payments.count == 2)
            #expect(reopened.spends.allSpends().count == 1)
            #expect(reopened.assets.assets.count == 1)
        }
    }

    @Test func renamingAndReorderingCategoriesKeepsTheirRecords() throws {
        let usage = try Usage()
        let hobby = try usage.categories.add(name: "Хобби", kind: .spending)
        let pets = try usage.categories.add(name: "Питомцы", kind: .spending)
        var food = try #require(usage.categories.categories(of: .spending).first)
        try usage.spends.save(snapshot(Fixture.record(.spending, 1_500, on: "2026-11-03", categoryID: food.id)))
        try usage.spends.save(snapshot(Fixture.record(.spending, 700, on: "2026-11-04", categoryID: pets)))
        let presetColours = Dictionary(uniqueKeysWithValues: usage.categories.categories(of: .spending).filter { $0.preset != nil }.map { ($0.id, $0.colorIndex) })

        food.customName = "Еда и кафе"
        try usage.categories.save(food)
        let ids = usage.categories.categories(of: .spending).map(\.id)
        try usage.categories.reorder([pets, hobby] + ids.filter { $0 != pets && $0 != hobby })

        let reopened = try usage.reopened()
        let spending = reopened.categories.categories(of: .spending)
        let groups = SpendCalculator().groups(of: reopened.spends.allSpends(), categories: reopened.categories.categories, baseCode: Usage.baseCode, convert: Usage.toBase)

        #expect(spending.prefix(2).map(\.title) == ["Питомцы", "Хобби"])
        #expect(spending.first { $0.id == food.id }?.title == "Еда и кафе")
        #expect(spending.filter { $0.preset != nil }.allSatisfy { presetColours[$0.id] == $0.colorIndex })
        #expect(groups.first { $0.category?.id == food.id }?.summary.amount == 1_500)
        #expect(groups.first { $0.category?.id == pets }?.summary.amount == 700)
    }

    @Test func reorderingCustomCategoriesKeepsTheirColours() throws {
        let usage = try Usage()
        let hobby = try usage.categories.add(name: "Хобби", kind: .spending)
        let pets = try usage.categories.add(name: "Питомцы", kind: .spending)
        let before = usage.categories.categories(of: .spending).filter { $0.preset == nil }.map { ($0.id, $0.colorIndex) }
        let ids = usage.categories.categories(of: .spending).map(\.id)
        try usage.categories.reorder([pets, hobby] + ids.filter { $0 != pets && $0 != hobby })

        let after = Dictionary(uniqueKeysWithValues: try usage.reopened().categories.categories(of: .spending).map { ($0.id, $0.colorIndex) })

        #expect(before.allSatisfy { after[$0.0] == $0.1 })
    }

    @Test func deletingACustomCategoryFreesItsColourWithoutRepaintingOthers() throws {
        let usage = try Usage()
        let hobby = try usage.categories.add(name: "Хобби", kind: .spending)
        let pets = try usage.categories.add(name: "Питомцы", kind: .spending)
        let colour = { (id: UUID) in usage.categories.categories(of: .spending).first { $0.id == id }?.colorIndex }
        let hobbyColour = try #require(colour(hobby))
        let petsColour = try #require(colour(pets))
        try usage.categories.delete(try #require(usage.categories.categories(of: .spending).first { $0.id == hobby }))
        let garden = try usage.categories.add(name: "Сад", kind: .spending)

        let reopened = try usage.reopened()
        let spending = reopened.categories.categories(of: .spending)
        let colours = spending.map(\.colorIndex)

        #expect(spending.first { $0.id == pets }?.colorIndex == petsColour)
        #expect(spending.first { $0.id == garden }?.colorIndex == hobbyColour)
        #expect(Set(colours).count == colours.count)
    }
}
