//
//  MonthlyCostSortTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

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
