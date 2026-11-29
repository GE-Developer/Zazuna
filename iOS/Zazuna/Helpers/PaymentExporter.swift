//
//  PaymentExporter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct PaymentExporter {
    private var header: [String] {
        [
            L10n("Export.kind"),
            L10n("Export.name"),
            L10n("PaymentForm.cost"),
            L10n("Currency.title"),
            L10n("PaymentForm.cycle"),
            L10n("PaymentForm.firstBillDate"),
            L10n("PaymentForm.lastBillDate"),
            L10n("PaymentDetail.nextPayment"),
            L10n("PaymentDetail.category"),
            L10n("PaymentForm.purpose"),
            L10n("PaymentDetail.website"),
            L10n("Export.status")
        ]
    }
    
    private let builder = CSVBuilder()
    private let recurrence = RecurrenceCalculator()
    private let calendar = Calendar.zazuna
    
    func file(
        for payments: [Payment],
        today: Date,
        category: (Payment) -> PaymentCategory?
    ) -> CSVFile {
        let rows = payments.map { payment in
            let next = payment.isArchived ? "" : nextDate(of: payment, today: today)
            
            return [
                payment.kind.title,
                payment.name,
                amountText(of: payment),
                payment.currencyCode,
                payment.cycle.title,
                calendar.dayString(from: payment.firstBillDate),
                payment.lastBillDate.map(calendar.dayString) ?? "",
                next,
                category(payment)?.title ?? "",
                payment.purpose,
                payment.website,
                status(of: payment, next: next)
            ]
        }
        
        return CSVFile(name: builder.fileName(ExportSection.payments.title, today: today), text: builder.text(header: header, rows: rows))
    }
    
    private func status(of payment: Payment, next: String) -> String {
        if payment.isArchived { return L10n("Export.inactive") }
        return next.isEmpty ? L10n("Due.finished") : L10n("Export.active")
    }
    
    private func amountText(of payment: Payment) -> String {
        payment.amount.map(builder.number) ?? ""
    }
    
    private func nextDate(of payment: Payment, today: Date) -> String {
        recurrence.nextDueDate(for: payment, from: today).map(calendar.dayString) ?? ""
    }
}
