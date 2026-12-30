//
//  ImportTotalsCheckTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct ImportTotalsCheckTests {
    private let codes: Set<String> = ["GEL", "USD", "EUR", "RUB"]
    private func draft(_ file: Int, _ amount: Decimal, income: Bool = false, code: String = "GEL", exclusion: ImportDraft.Exclusion? = nil) -> ImportDraft {
        let spend = Spend(kind: income ? .income : .spending, amount: amount, currencyCode: code, day: .now)
        return ImportDraft(id: UUID(), file: file, spend: spend, exclusion: exclusion, isIncluded: exclusion == nil, marks: [])
    }
    
    private func total(_ kind: String, _ amount: String, code: String = "", negative: Bool = false) -> ImportPartTotal {
        ImportPartTotal(kind: kind, amount: amount, currency: code, negative: negative)
    }
    
    @Test func totalsThatAddUpMatch() {
        let drafts = [draft(0, 100), draft(0, 20.5), draft(0, 3000, income: true), draft(0, 50, exclusion: .ownTransfer), draft(0, 999, exclusion: .pending)]
        let totals = [
            (file: 0, total: total("total_out", "170.50")),
            (file: 0, total: total("total_in", "3000")),
            (file: 0, total: total("opening_balance", "200", negative: true)),
            (file: 0, total: total("closing_balance", "2629.50"))
        ]
        let results = ImportTotalsCheck().check(drafts: drafts, totals: totals, statementCurrencies: [0: "GEL"], knownCodes: codes)
        #expect(results.count == 1)
        #expect(results.first?.isMatch == true)
    }
    
    @Test func missingRowsShowAsGaps() {
        let drafts = [draft(0, 100), draft(0, 3000, income: true)]
        let totals = [(file: 0, total: total("total_out", "220")), (file: 0, total: total("total_in", "3000"))]
        let result = ImportTotalsCheck().check(drafts: drafts, totals: totals, statementCurrencies: [0: "GEL"], knownCodes: codes).first
        #expect(result?.gaps == [ImportTotalsCheck.Gap(kind: .moneyOut, difference: 120)])
    }
    
    @Test func conflictingTotalsAndOtherCurrenciesAreLeftAlone() {
        let drafts = [draft(0, 100), draft(1, 10, code: "USD")]
        let totals = [
            (file: 0, total: total("total_out", "100")),
            (file: 0, total: total("total_out", "40")),
            (file: 1, total: total("total_out", "10", code: "USD"))
        ]
        let results = ImportTotalsCheck().check(drafts: drafts, totals: totals, statementCurrencies: [:], knownCodes: codes)
        #expect(results.map(\.file) == [1])
        #expect(results.first?.currency == "USD")
        #expect(results.first?.isMatch == true)
    }
    
    @Test func onlyACentOfRoundingIsForgiven() {
        let drafts = [draft(0, Decimal(string: "999.99")!)]
        let cent = [(file: 0, total: total("total_out", "1000.00"))]
        #expect(ImportTotalsCheck().check(drafts: drafts, totals: cent, statementCurrencies: [0: "GEL"], knownCodes: codes).first?.isMatch == true)
        let coffee = [(file: 0, total: total("total_out", "1004.99"))]
        #expect(ImportTotalsCheck().check(drafts: drafts, totals: coffee, statementCurrencies: [0: "GEL"], knownCodes: codes).first?.gaps == [ImportTotalsCheck.Gap(kind: .moneyOut, difference: 5)])
    }
    
    @Test func aSignOnMoneyOutIsIgnoredAndBalancesWorkAlone() {
        let drafts = [draft(0, 100), draft(0, 30, income: true)]
        let signed = [(file: 0, total: total("total_out", "100", negative: true))]
        #expect(ImportTotalsCheck().check(drafts: drafts, totals: signed, statementCurrencies: [0: "GEL"], knownCodes: codes).first?.isMatch == true)
        let balances = [(file: 0, total: total("opening_balance", "500")), (file: 0, total: total("closing_balance", "400"))]
        #expect(ImportTotalsCheck().check(drafts: drafts, totals: balances, statementCurrencies: [0: "GEL"], knownCodes: codes).first?.gaps == [ImportTotalsCheck.Gap(kind: .balance, difference: -30)])
    }
    
    @Test func totalsFollowTheCurrencyRowsWereReadIn() {
        let rub = [draft(0, 500, code: "RUB")]
        let oldCode = [(file: 0, total: total("total_out", "500", code: "RUR"))]
        #expect(ImportTotalsCheck().check(drafts: rub, totals: oldCode, statementCurrencies: [0: "RUR"], knownCodes: codes).first?.isMatch == true)
        
        let usd = [draft(0, 100, code: "USD")]
        let equivalent = [(file: 0, total: total("total_out", "270", code: "GEL")), (file: 0, total: total("total_out", "100", code: "USD"))]
        let results = ImportTotalsCheck().check(drafts: usd, totals: equivalent, statementCurrencies: [0: "USD"], knownCodes: codes)
        #expect(results.map(\.currency) == ["USD"])
        #expect(results.first?.isMatch == true)
    }
    
    @Test func aCardBalancePrintedAsAPlusStillMatches() {
        let drafts = [draft(0, 50)]
        let owed = [(file: 0, total: total("opening_balance", "100")), (file: 0, total: total("closing_balance", "150"))]
        #expect(ImportTotalsCheck().check(drafts: drafts, totals: owed, statementCurrencies: [0: "GEL"], knownCodes: codes).first?.isMatch == true)
    }
    
    @Test func skippedFilesAreNotChecked() {
        let drafts = [draft(0, 100)]
        let totals = [(file: 0, total: total("total_out", "500"))]
        #expect(ImportTotalsCheck().check(drafts: drafts, totals: totals, statementCurrencies: [0: "GEL"], knownCodes: codes, skippedFiles: [0]).isEmpty)
    }
}
