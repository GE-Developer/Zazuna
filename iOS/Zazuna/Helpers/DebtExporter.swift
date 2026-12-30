//
//  DebtExporter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct DebtExporter {
    private var header: [String] {
        [
            L10n("Export.name"),
            L10n("Ledger.kind"),
            titles.category,
            L10n("Debts.amount"),
            L10n("Debts.repaid.column"),
            L10n("Export.left"),
            titles.currency,
            L10n("Debts.due"),
            titles.note
        ]
    }
    
    private let titles = CommonTitles()
    private let builder = CSVBuilder()
    private let calendar = Calendar.zazuna
    private let calculator = DebtCalculator()
    
    func file(for debts: [Debt], today: Date, payments: (UUID) -> [DebtPayment]) -> CSVFile {
        let ordered = DebtKind.allCases.flatMap { kind in debts.filter { $0.kind == kind } }
        let rows = ordered.map { debt -> [String] in
            let repaid = calculator.repaid(by: payments(debt.id))
            
            return [
                debt.name,
                debt.kind.title,
                debt.category.title,
                builder.number(debt.amount),
                builder.number(repaid),
                builder.number(calculator.left(of: debt, repaid: repaid)),
                debt.currencyCode,
                debt.dueDate.map { calendar.dayString(from: $0) } ?? "",
                debt.note
            ]
        }
        
        return CSVFile(name: builder.fileName(ExportSection.debts.title, today: today), text: builder.text(header: header, rows: rows))
    }
}
