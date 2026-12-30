//
//  PaymentEntity + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension PaymentEntity {
    var chargeEntities: [PaymentChargeEntity] {
        (charges as? Set<PaymentChargeEntity>).map { Array($0) } ?? []
    }
    
    var payment: Payment? {
        guard
            let id,
            let name,
            let currencyCode,
            let firstBillDate = Calendar.zazuna.date(fromDay: firstBillDay ?? "")
        else { return nil }
        
        return Payment(
            id: id,
            kind: PaymentKind(rawValue: kind ?? "") ?? .subscription,
            name: name,
            purpose: purpose ?? "",
            amount: amount as Decimal?,
            currencyCode: currencyCode,
            cycle: BillingCycle(rawValue: cycle ?? "") ?? .monthly,
            firstBillDate: firstBillDate,
            lastBillDate: Calendar.zazuna.date(fromDay: lastBillDay ?? ""),
            categoryID: category?.id,
            website: website ?? "",
            icon: PaymentIcon(storedValue: iconURL),
            colorHex: colorHex,
            reminder: ReminderOffset(rawValue: reminder ?? "") ?? .none,
            isArchived: isArchived,
            pauses: PauseCoder().pauses(from: pauses ?? ""),
            pastPrices: PastPriceCoder().prices(from: pastPrices ?? ""),
            paidAmounts: paidAmounts(in: currencyCode),
            markedAt: markedAt(in: currencyCode),
            sortOrder: Int(sortOrder),
            createdAt: createdAt ?? firstBillDate,
            importDay: importDay
        )
    }
    
    func update(from payment: Payment, category: CategoryEntity?) {
        id = payment.id
        kind = payment.kind.rawValue
        name = payment.name
        purpose = payment.purpose
        amount = payment.amount.map { $0 as NSDecimalNumber }
        currencyCode = payment.currencyCode
        cycle = payment.cycle.rawValue
        firstBillDay = Calendar.zazuna.dayString(from: payment.firstBillDate)
        lastBillDay = payment.lastBillDate.map { Calendar.zazuna.dayString(from: $0) }
        website = payment.website
        iconURL = payment.icon.storedValue
        colorHex = payment.colorHex
        reminder = payment.reminder.rawValue
        isArchived = payment.isArchived
        pauses = PauseCoder().text(from: payment.pauses)
        pastPrices = PastPriceCoder().text(from: payment.pastPrices)
        sortOrder = Int32(payment.sortOrder)
        createdAt = payment.createdAt
        importDay = payment.importDay
        self.category = category
    }
    
    private func paidAmounts(in currencyCode: String) -> [String: Decimal] {
        var amounts: [String: Decimal] = [:]
        
        for charge in chargeEntities where charge.currencyCode == currencyCode {
            guard let day = charge.billDay, let amount = charge.amount as Decimal? else { continue }
            amounts[day] = amount
        }
        
        return amounts
    }
    
    private func markedAt(in currencyCode: String) -> [String: Date] {
        var moments: [String: Date] = [:]
        
        for charge in chargeEntities where charge.currencyCode == currencyCode {
            guard let day = charge.billDay, charge.amount != nil, let createdAt = charge.createdAt else { continue }
            moments[day] = createdAt
        }
        
        return moments
    }
}
