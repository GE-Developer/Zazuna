//
//  GoalExporter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct GoalExporter {
    private let builder = CSVBuilder()
    private let calendar = Calendar.zazuna
    private let calculator = GoalCalculator()
    
    func file(
        for moves: [GoalMove],
        goals: [Goal],
        today: Date,
        exchange: ConversionCalculator.Exchange,
        income: (UUID) -> String?
    ) -> CSVFile {
        let names = Dictionary(goals.map { ($0.id, $0) }) { first, _ in first }
        let rows = moves.reversed().compactMap { move -> [String]? in
            guard let goal = names[move.goalID] else { return nil }
            
            return [
                calendar.dayString(from: move.day),
                goal.name,
                move.kind.title,
                builder.number(move.kind.sign * move.amount),
                move.currencyCode,
                calculator.amount(of: move, in: goal.currencyCode, exchange: exchange).map { builder.number(move.kind.sign * $0) } ?? "",
                goal.currencyCode,
                move.incomeID.flatMap(income) ?? "",
                move.note
            ]
        }
        
        return CSVFile(name: builder.fileName(ExportSection.goals.title, today: today), text: builder.text(header: header, rows: rows))
    }
    
    private var header: [String] {
        [
            L10n("Spends.date"),
            L10n("Export.goal"),
            L10n("Ledger.kind"),
            L10n("Spends.amount"),
            L10n("Currency.title"),
            L10n("Export.goalAmount"),
            L10n("Export.goalCurrency"),
            L10n("Export.fromIncome"),
            L10n("Spends.note")
        ]
    }
}
