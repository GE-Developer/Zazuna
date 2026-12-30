//
//  SpendExporter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct SpendExporter {
    private let titles = CommonTitles()
    private let builder = CSVBuilder()
    private let calendar = Calendar.zazuna
    
    func file(
        kind: JournalKind,
        today: Date,
        baseCode: String,
        baseAmount: @escaping @Sendable (Spend) -> Decimal?,
        category: @escaping @Sendable (Spend) -> String?,
        load: @escaping @Sendable () async throws -> [Spend]
    ) -> CSVFile {
        let columns = header(baseCode: baseCode)
        let noCategory = PaymentCategory.noCategoryTitle
        let builder = builder
        let calendar = calendar
        
        return CSVFile(name: builder.fileName(kind.exportName, today: today)) {
            let spends = try await load()
            return Self.text(
                of: spends,
                kind: kind,
                header: columns,
                noCategory: noCategory,
                builder: builder,
                calendar: calendar,
                baseAmount: baseAmount,
                category: category
            )
        }
    }
    
    private func header(baseCode: String) -> [String] {
        [
            titles.date,
            titles.amount,
            titles.currency,
            String(format: L10n("Export.baseAmount"), baseCode),
            titles.category,
            titles.note
        ]
    }
    
    nonisolated private static func text(
        of spends: [Spend],
        kind: JournalKind,
        header: [String],
        noCategory: String,
        builder: CSVBuilder,
        calendar: Calendar,
        baseAmount: (Spend) -> Decimal?,
        category: (Spend) -> String?
    ) -> String {
        let rows = spends.filter { $0.kind == kind }.reversed().map { spend in
            [
                calendar.dayString(from: spend.day),
                builder.number(spend.amount),
                spend.currencyCode,
                baseAmount(spend).map { builder.number($0) } ?? "",
                category(spend) ?? noCategory,
                spend.note
            ]
        }
        
        return builder.text(header: header, rows: rows)
    }
}
