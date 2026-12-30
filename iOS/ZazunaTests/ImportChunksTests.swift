//
//  ImportChunksTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
struct ImportChunksTests {
    private let today = Fixture.day("2026-11-20")
    private let now = Fixture.moment("2026-11-20", 12)
    
    private func imported(_ count: Int, _ kind: JournalKind = .spending) -> [Spend] {
        (0..<count).map { index in
            var spend = Fixture.record(kind, Decimal(index + 1), on: "2026-11-10", note: "Импорт \(index)")
            spend.createdAt = Fixture.moment("2026-11-12", 10)
            spend.importDay = "2026-11-12"
            return SpendCalculator().snapshot(of: spend, baseCode: Usage.baseCode) { Usage.toBase($0, $1) }
        }
    }
    
    private func importedPayment(_ name: String, _ amount: Decimal, first: String, in usage: Usage) throws -> Payment {
        var payment = Fixture.payment(name: name, amount: amount, first: first)
        payment.importDay = "2026-11-02"
        payment.createdAt = Fixture.moment("2026-11-02", 12)
        try usage.payments.save(payment)
        return payment
    }
    
    @Test func deleteImportedRemovesInChunksAndKeepsTheBalance() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let keeper = usage.balanceKeeper(service: service)
        try usage.balance.save(BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-11-01", 9), calendar: Fixture.calendar))
        let netflix = try importedPayment("Netflix", 799, first: "2026-11-05", in: usage)
        let spotify = try importedPayment("Spotify", 299, first: "2026-11-06", in: usage)
        var spendIDs: [UUID] = []
        try await usage.spends.insert(imported(250)) { spendIDs += $0 }
        let before = try await service.load(today: today).summary
        let spendRevision = usage.spends.revision
        let incomeRevision = usage.incomes.revision
        var chunks: [[UUID]] = []
        
        try await keeper.delete(spendIDs: spendIDs, incomeIDs: [], paymentIDs: [netflix.id, spotify.id], now: now) { chunks.append($0) }
        
        let spendRefreshes = usage.spends.revision - spendRevision
        let incomeRefreshes = usage.incomes.revision - incomeRevision
        let after = try await service.load(today: today).summary
        
        #expect(chunks.map(\.count) == [2, 100, 100, 50])
        #expect(chunks.first == [netflix.id, spotify.id])
        #expect(Array(chunks.dropFirst().joined()) == spendIDs)
        #expect(usage.payments.payments.isEmpty)
        #expect(usage.spends.allSpends().isEmpty)
        #expect(before?.amount == 48_902)
        #expect(after == before)
        #expect(spendRefreshes == 1)
        #expect(incomeRefreshes == 1)
    }
    
    @Test func eraseBetweenDeleteChunksStops() async throws {
        let usage = try Usage()
        let keeper = usage.balanceKeeper(service: usage.balanceService)
        let stack = usage.stack
        var spendIDs: [UUID] = []
        var incomeIDs: [UUID] = []
        try await usage.spends.insert(imported(150)) { spendIDs += $0 }
        try await usage.incomes.insert(imported(50, .income)) { incomeIDs += $0 }
        var chunks: [[UUID]] = []
        
        await #expect(throws: CancellationError.self) {
            try await keeper.delete(spendIDs: spendIDs, incomeIDs: incomeIDs, paymentIDs: [], now: now) { ids in
                chunks.append(ids)
                stack.erase()
            }
        }
        
        #expect(chunks == [Array(spendIDs.prefix(100))])
        #expect(try stack.count(of: SpendEntity.self) == 0)
        #expect(try stack.count(of: BalanceEntity.self) == 0)
        #expect(stack.pendingChanges() == 0)
    }
}
