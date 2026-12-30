//
//  BalanceFormTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct BalanceFormTests {
    @Test func aSumThatMovedWhileTheFormWasOpenIsShownBeforeItIsSaved() async throws {
        let usage = try await started()
        let form = usage.run { BalanceFormViewModel(draft: usage.balanceService.newDraft()) }
        _ = try usage.spend(1_000, on: "2026-11-20")
        await usage.balanceService.refresh(today: Usage.now)
        
        #expect(!usage.run { form.save() })
        #expect(form.amount.value == Decimal(49_000))
        #expect(!form.hasChanges)
        #expect(usage.balance.records.count == 1)
        
        #expect(usage.run { form.save() })
        #expect(usage.balance.records.map(\.amount) == [50_000, 49_000])
        #expect(usage.balance.records.last?.day == Usage.today)
    }
    
    @Test func aTypedSumStaysAndIsMeasuredAgainstTheNewOne() async throws {
        let usage = try await started()
        let form = usage.run { BalanceFormViewModel(draft: usage.balanceService.newDraft()) }
        form.amount.fill(45_000)
        _ = try usage.spend(1_000, on: "2026-11-20")
        await usage.balanceService.refresh(today: Usage.now)
        
        usage.run {
            #expect(!form.refreshPrefill())
            #expect(form.amount.value == Decimal(45_000))
            #expect(form.hint == BalanceItemFactory().differenceText(-4_000, baseCode: "RUB", isApproximate: false))
            #expect(form.save())
        }
        #expect(usage.balance.records.map(\.amount) == [50_000, 45_000])
    }
    
    @Test func aNegativeSumReopensWithItsSignAndKeepsItsDay() throws {
        let usage = try Usage()
        let form = usage.run { BalanceFormViewModel(draft: usage.balanceService.newDraft()) }
        
        #expect(!form.canSave)
        
        form.amount.fill(3_250)
        form.isNegative = true
        
        #expect(usage.run(at: Fixture.moment("2026-11-03", 9)) { form.save() })
        
        let record = try #require(usage.balance.start)
        let edited = usage.run { BalanceFormViewModel(draft: usage.balanceService.editDraft(for: record)) }
        
        #expect(record.amount == Decimal(-3_250))
        #expect(edited.isNegative)
        #expect(edited.amount.value == Decimal(3_250))
        #expect(!edited.hasChanges)
        
        edited.isNegative = false
        
        #expect(edited.hasChanges)
        #expect(usage.run { edited.save() })
        #expect(usage.balance.records.map(\.id) == [record.id])
        #expect(usage.balance.start?.amount == Decimal(3_250))
        #expect(usage.balance.start?.createdAt == record.createdAt)
        #expect(!edited.isDeleted)
        
        try usage.balance.delete(record)
        
        #expect(edited.isDeleted)
    }
    
    @Test func aCurrencyWithoutARateCannotBeSaved() throws {
        let usage = try Usage()
        
        usage.run {
            let form = BalanceFormViewModel(draft: usage.balanceService.newDraft())
            form.amount.fill(100)
            form.currencyCode = "ZZZ"
            
            #expect(!form.canSave)
            #expect(form.hint == L10n("Assets.noRate"))
            #expect(!form.save())
            #expect(!usage.balance.hasRecords)
            
            form.currencyCode = "USD"
            
            #expect(form.canSave)
            #expect(form.save())
        }
        #expect(usage.balance.start?.currencyCode == "USD")
    }
    
    // MARK: - Helpers
    
    private func started() async throws -> Usage {
        let usage = try Usage()
        try usage.balance.save(BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-11-01", 9), calendar: Fixture.calendar))
        await usage.balanceService.refresh(today: Usage.now)
        return usage
    }
}
