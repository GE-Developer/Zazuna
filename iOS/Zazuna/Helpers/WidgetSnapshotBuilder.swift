//
//  WidgetSnapshotBuilder.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct WidgetSnapshotBuilder {
    var calendar = Calendar.zazuna
    
    private let months = 12
    
    func snapshot(of source: WidgetSource, now: Date) -> WidgetSnapshot {
        WidgetSnapshot(
            isPremium: source.isPremium,
            premiumUntil: source.premiumUntil,
            languageID: source.languageID,
            accentColor: source.accentColor,
            baseCode: source.baseCode,
            dues: source.payments
                .flatMap { dues(of: $0, source: source, now: now) }
                .sorted { ($0.day, $0.name) < ($1.day, $1.name) },
            spends: source.spends
        )
    }
    
    private func dues(of payment: Payment, source: WidgetSource, now: Date) -> [PaymentDue] {
        guard
            let start = calendar.dateInterval(of: .month, for: now)?.start,
            let end = calendar.date(byAdding: .month, value: months, to: start)
        else { return [] }
        
        return RecurrenceCalculator(calendar: calendar)
            .dueDates(for: payment, from: start, until: end)
            .map { due(of: payment, on: $0, source: source) }
    }
    
    private func due(of payment: Payment, on date: Date, source: WidgetSource) -> PaymentDue {
        let price = payment.price(on: date, calendar: calendar)
        
        return PaymentDue(
            paymentID: payment.id,
            name: payment.name,
            amount: price,
            currencyCode: payment.currencyCode,
            baseAmount: price.flatMap { baseAmount($0, code: payment.currencyCode, source: source) },
            day: calendar.dayString(from: date),
            isPaid: payment.paidAmount(on: date, calendar: calendar) != nil,
            colorHex: payment.colorHex,
            iconValue: payment.icon.storedValue
        )
    }
    
    private func baseAmount(_ amount: Decimal, code: String, source: WidgetSource) -> Decimal? {
        guard code != source.baseCode else { return amount }
        return source.rates?.convert(amount, from: code, to: source.baseCode)
    }
}
