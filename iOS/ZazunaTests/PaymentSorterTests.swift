//
//  PaymentSorterTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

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
