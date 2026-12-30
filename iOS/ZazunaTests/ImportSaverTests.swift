//
//  ImportSaverTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
struct ImportSaverTests {
    private let history = ImportHistoryStore(url: nil)
    private let files = ["statement.csv"]
    
    private func draft(_ spend: Spend) -> ImportDraft {
        ImportDraft(id: spend.id, file: 0, spend: spend, isIncluded: true, marks: [])
    }
    
    private func draft(_ payment: Payment) -> ImportDraft {
        ImportDraft(id: payment.id, file: 0, payment: payment, isIncluded: true, marks: [])
    }
    
    private func closedPayments() throws -> PaymentStore {
        let file = try TestPlace.folder().appending(path: "File")
        try Data().write(to: file)
        let stack = CoreDataStack(storeURL: file.appending(path: "Store.sqlite"))
        return PaymentStore(stack: stack, purchases: Fixture.purchases())
    }
    
    @Test func importAndUndoLeaveTheBalanceAlone() async throws {
        let usage = try Usage()
        try usage.balance.save(BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-11-01", 9), calendar: Fixture.calendar))
        let coffee = Fixture.record(.spending, 300, on: "2026-11-03")
        let salary = Fixture.record(.income, 900, on: "2026-11-04")
        let netflix = Fixture.payment(name: "Netflix", amount: 799, first: "2026-11-05")
        let drafts = [draft(coffee), draft(salary), draft(netflix)]
        let before = try await usage.balanceService.load(today: Usage.today).summary
        
        let record = try await usage.run { try await ImportSaver(history: history).save(drafts, files: files) }
        
        let saved = try await usage.balanceService.load(today: Usage.today).summary
        let kept = history.records
        let isUndone = try await usage.run { try await history.undo(record) }
        let after = try await usage.balanceService.load(today: Usage.today).summary
        
        #expect(before?.amount == Decimal(50_000))
        #expect(saved == before)
        #expect(after == before)
        #expect(record.spendIDs == [coffee.id])
        #expect(record.incomeIDs == [salary.id])
        #expect(record.paymentIDs == [netflix.id])
        #expect(kept == [record])
        #expect(isUndone)
        #expect(usage.spends.allSpends().isEmpty)
        #expect(usage.incomes.allSpends().isEmpty)
        #expect(usage.payments.payments.isEmpty)
        #expect(history.records.isEmpty)
    }
    
    @Test func everythingSavedCarriesTheDayItWasSaved() async throws {
        let usage = try Usage()
        let moment = Fixture.moment("2026-11-25", 10)
        var coffee = Fixture.record(.spending, 300, on: "2026-11-03")
        var salary = Fixture.record(.income, 900, on: "2026-11-04")
        var netflix = Fixture.payment(name: "Netflix", first: "2026-11-05")
        coffee.importDay = "2026-11-20"
        salary.importDay = "2026-11-20"
        netflix.importDay = "2026-11-20"
        let drafts = [draft(coffee), draft(salary), draft(netflix)]
        
        let record = try await usage.run(at: moment) { try await ImportSaver(history: history).save(drafts, files: files) }
        
        #expect(record.date == moment)
        #expect(record.files == files)
        #expect(usage.spends.allSpends().map(\.importDay) == ["2026-11-25"])
        #expect(usage.incomes.allSpends().map(\.importDay) == ["2026-11-25"])
        #expect(usage.payments.payments.map(\.importDay) == ["2026-11-25"])
    }
    
    @Test func failureAtThePaymentsLeavesARecordThatCanBeUndone() async throws {
        let usage = try Usage()
        let payments = try closedPayments()
        let coffee = Fixture.record(.spending, 300, on: "2026-11-03")
        let salary = Fixture.record(.income, 900, on: "2026-11-04")
        let drafts = [draft(coffee), draft(salary), draft(Fixture.payment())]
        
        await #expect(throws: StoreFailure.unavailable) {
            try await usage.run { try await ImportSaver(payments: payments, history: history).save(drafts, files: files) }
        }
        
        let record = try #require(history.records.first)
        #expect(history.records.count == 1)
        #expect(record.spendIDs == [coffee.id])
        #expect(record.incomeIDs == [salary.id])
        #expect(record.paymentIDs.isEmpty)
        #expect(usage.spends.count() == 1)
        
        let isUndone = try await usage.run { try await history.undo(record) }
        
        #expect(isUndone)
        #expect(usage.spends.allSpends().isEmpty)
        #expect(usage.incomes.allSpends().isEmpty)
        #expect(history.records.isEmpty)
    }
    
    @Test func eraseBetweenChunksWritesNoHistory() async throws {
        let usage = try Usage()
        let stack = usage.stack
        let drafts = (1...120).map { draft(Fixture.record(.spending, Decimal($0), on: "2026-11-03")) }
        stack.onLocalChange { [weak stack] in stack?.erase() }
        
        await #expect(throws: CancellationError.self) {
            try await usage.run { try await ImportSaver(history: history).save(drafts, files: files) }
        }
        
        #expect(history.records.isEmpty)
        #expect(try stack.count(of: SpendEntity.self) == 0)
    }
    
    @Test func eraseDuringTheLastChunkWritesNoHistory() async throws {
        let usage = try Usage()
        let stack = usage.stack
        let history = history
        stack.onLocalChange { [weak stack] in
            stack?.erase()
            history.reset()
        }
        
        let record = try await usage.run {
            try await ImportSaver(history: history).save([draft(Fixture.record(.spending, 300, on: "2026-11-03"))], files: files)
        }
        
        #expect(record.count == 1)
        #expect(history.records.isEmpty)
        #expect(try stack.count(of: SpendEntity.self) == 0)
    }
    
    @Test func aCatalogServiceFillsThePaymentButNotItsCategoryAndPrice() {
        let service = ServicePreset(
            name: "Netflix",
            website: "netflix.com",
            category: .entertainment,
            colorHex: "E50914",
            isPopular: true,
            cycle: .yearly,
            logo: "netflix",
            expense: nil
        )
        var payment = Fixture.payment(name: "NETFLIX", amount: 799)
        
        payment.apply(service)
        
        #expect(payment.name == "Netflix")
        #expect(payment.website == "netflix.com")
        #expect(payment.icon == .logo("netflix"))
        #expect(payment.colorHex == "E50914")
        #expect(payment.amount == Decimal(799))
        #expect(payment.cycle == .monthly)
        #expect(payment.categoryID == nil)
    }
}
