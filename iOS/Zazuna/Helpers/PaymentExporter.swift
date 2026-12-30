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
            titles.amount,
            titles.currency,
            titles.cycle,
            L10n("PaymentForm.firstBillDate"),
            L10n("PaymentForm.lastBillDate"),
            L10n("PaymentDetail.nextPayment"),
            titles.category,
            titles.note,
            L10n("PaymentForm.website"),
            L10n("Export.status")
        ]
    }
    
    private let titles = CommonTitles()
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
                payment.lastBillDate.map { calendar.dayString(from: $0) } ?? "",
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
        payment.amount.map { builder.number($0) } ?? ""
    }
    
    private func nextDate(of payment: Payment, today: Date) -> String {
        recurrence.nextDueDate(for: payment, from: today).map { calendar.dayString(from: $0) } ?? ""
    }
}
