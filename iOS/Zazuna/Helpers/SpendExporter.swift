//
//  SpendExporter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct SpendExporter {
    private let builder = CSVBuilder()
    private let calendar = Calendar.zazuna
    
    func file(
        for spends: [Spend],
        kind: JournalKind,
        today: Date,
        baseCode: String,
        baseAmount: (Spend) -> Decimal?,
        category: (Spend) -> PaymentCategory?
    ) -> CSVFile {
        let rows = spends.filter { $0.kind == kind }.reversed().map { spend in
            [
                calendar.dayString(from: spend.day),
                builder.number(spend.amount),
                spend.currencyCode,
                baseAmount(spend).map(builder.number) ?? "",
                category(spend)?.title ?? L10n("Payments.Section.noCategory"),
                spend.note
            ]
        }
        
        return CSVFile(name: builder.fileName(kind.exportName, today: today), text: builder.text(header: header(baseCode: baseCode), rows: rows))
    }
    
    private func header(baseCode: String) -> [String] {
        [
            L10n("Spends.date"),
            L10n("Spends.amount"),
            L10n("Currency.title"),
            String(format: L10n("Export.baseAmount"), baseCode),
            L10n("PaymentDetail.category"),
            L10n("Spends.note")
        ]
    }
}
