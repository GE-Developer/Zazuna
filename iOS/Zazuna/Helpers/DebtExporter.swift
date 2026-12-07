//
//  DebtExporter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct DebtExporter {
    private let builder = CSVBuilder()
    private let calendar = Calendar.zazuna
    private let calculator = DebtCalculator()
    
    func file(for debts: [Debt], today: Date, payments: (UUID) -> [DebtPayment]) -> CSVFile {
        let rows = debts.map { debt -> [String] in
            let repaid = calculator.repaid(by: payments(debt.id))
            
            return [
                debt.name,
                debt.category.title,
                builder.number(debt.amount),
                builder.number(repaid),
                builder.number(calculator.left(of: debt, repaid: repaid)),
                debt.currencyCode,
                debt.dueDate.map(calendar.dayString(from:)) ?? "",
                debt.note
            ]
        }
        
        return CSVFile(name: builder.fileName(ExportSection.debts.title, today: today), text: builder.text(header: header, rows: rows))
    }
    
    private var header: [String] {
        [
            L10n("Export.name"),
            L10n("PaymentDetail.category"),
            L10n("Debts.amount"),
            L10n("Debts.repaid.column"),
            L10n("Debts.left"),
            L10n("Currency.title"),
            L10n("Debts.due"),
            L10n("Spends.note")
        ]
    }
}
