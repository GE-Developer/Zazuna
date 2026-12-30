//
//  ImportTotalsCheck.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ImportTotalsCheck: Sendable {
    struct Gap: Sendable, Equatable {
        enum Kind: Sendable, Equatable {
            case moneyOut
            case moneyIn
            case balance
        }
        
        let kind: Kind
        let difference: Decimal
    }
    
    struct Result: Sendable, Equatable, Identifiable {
        var id: String {
            "\(file)/\(currency)"
        }
        
        var isMatch: Bool {
            gaps.isEmpty
        }
        
        let file: Int
        let currency: String
        let gaps: [Gap]
    }
    
    private let oneCent = Decimal(sign: .plus, exponent: -2, significand: 1)
    
    func check(drafts: [ImportDraft], totals: [(file: Int, total: ImportPartTotal)], statementCurrencies: [Int: String], knownCodes: Set<String>, skippedFiles: Set<Int> = []) -> [Result] {
        var results: [Result] = []
        for file in Set(totals.map(\.file)).subtracting(skippedFiles).sorted() {
            let rows = drafts.filter { $0.file == file && $0.exclusion != .pending }.compactMap(\.spend)
            let currenciesRead = Set(rows.map(\.currencyCode))
            let statementCode = statementCurrencies[file].flatMap { currenciesRead.contains($0) ? $0 : nil }
            let fileCurrency = statementCode ?? mostCommonCurrency(rows)
            var byCurrency: [String: [ImportPartTotal]] = [:]
            for entry in totals where entry.file == file {
                let printed = entry.total.currency
                let isKnownCode = !printed.isEmpty && knownCodes.contains(printed)
                guard let code = isKnownCode ? printed : fileCurrency, currenciesRead.contains(code) else { continue }
                byCurrency[code, default: []].append(entry.total)
            }
            for (code, printed) in byCurrency.sorted(by: { $0.key < $1.key }) {
                let codeRows = rows.filter { $0.currencyCode == code }
                let moneyOut = codeRows.filter { $0.kind != .income }.reduce(Decimal(0)) { $0 + $1.amount }
                let moneyIn = codeRows.filter { $0.kind == .income }.reduce(Decimal(0)) { $0 + $1.amount }
                let printedOut = uniqueTotal("total_out", in: printed)
                let printedIn = uniqueTotal("total_in", in: printed)
                var gaps: [Gap] = []
                var checks = 0
                if let printedOut {
                    checks += 1
                    gaps += gap(.moneyOut, statement: printedOut, read: moneyOut)
                }
                if let printedIn {
                    checks += 1
                    gaps += gap(.moneyIn, statement: printedIn, read: moneyIn)
                }
                let hasBothTurnovers = printedOut != nil && printedIn != nil
                if !hasBothTurnovers, let opening = uniqueTotal("opening_balance", in: printed), let closing = uniqueTotal("closing_balance", in: printed) {
                    checks += 1
                    let change = closing - opening
                    let readChange = moneyIn - moneyOut
                    let printsDebtAsPlus = abs(change + readChange) <= oneCent
                    if !printsDebtAsPlus {
                        gaps += gap(.balance, statement: change, read: readChange)
                    }
                }
                if checks > 0 {
                    results.append(Result(file: file, currency: code, gaps: gaps))
                }
            }
        }
        return results
    }
    
    private func uniqueTotal(_ kind: String, in totals: [ImportPartTotal]) -> Decimal? {
        let isBalance = kind.hasSuffix("_balance")
        let values = Set(totals.filter { $0.kind == kind }.compactMap { total in
            Decimal(string: total.amount, locale: .posix).map { isBalance && total.negative ? -$0 : $0 }
        })
        return values.count == 1 ? values.first : nil
    }
    
    private func gap(_ kind: Gap.Kind, statement: Decimal, read: Decimal) -> [Gap] {
        let difference = statement - read
        return abs(difference) <= oneCent ? [] : [Gap(kind: kind, difference: difference)]
    }
    
    private func mostCommonCurrency(_ rows: [Spend]) -> String? {
        Dictionary(grouping: rows, by: \.currencyCode)
            .max { $0.value.count == $1.value.count ? $0.key > $1.key : $0.value.count < $1.value.count }?.key
    }
}
