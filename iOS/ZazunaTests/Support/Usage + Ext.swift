//
//  Usage + Ext.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

extension Usage {
    var cardValues: CardValueFormatter {
        CardValueFormatter(locale: LanguageManager.shared.locale, calendar: Fixture.calendar)
    }
    
    func cardRows(at now: Date = Usage.now) -> CardRowFactory {
        run(at: now) { CardRowFactory(calendar: Fixture.calendar, now: now) }
    }
    
    func showCards() -> ShowCardFactory {
        run {
            let values = cardValues
            return ShowCardFactory(
                locale: values.locale,
                calendar: Fixture.calendar,
                now: Usage.now,
                rows: cardRows(),
                ops: CardOpFactory(calendar: Fixture.calendar, now: Usage.now),
                ages: CardAgeFormatter(locale: values.locale, calendar: Fixture.calendar, now: Usage.now),
                values: values
            )
        }
    }
    
    func cardWriter() -> CardWriter {
        run { CardWriter { _, _ in true } }
    }
    
    func receive(_ plan: IncomePlan, planned day: String, on markDay: Date = Usage.today) throws -> Spend {
        let expectation = ExpectedIncome(plan: plan, date: Fixture.day(day))
        let receipt = IncomeScheduleCalculator(calendar: Fixture.calendar).receipt(for: expectation, today: markDay)
        try planService.record(receipt)
        return receipt
    }
    
    func header(_ kind: PaymentKind, mode: CostMode = .timeAdjusted, period: CostPeriod = .month, today: Date = Usage.today) -> CostSummary {
        TotalsCalculator(calendar: Fixture.calendar).summary(
            of: payments.payments.filter { $0.kind == kind && !$0.isArchived },
            mode: mode,
            period: period,
            today: today,
            convert: Usage.toBase
        )
    }
    
    func paymentHistory(_ id: UUID, today: Date = Usage.today) throws -> PaymentHistory {
        let payment = try #require(payments.payment(id: id))
        return PaymentHistoryCalculator(calendar: Fixture.calendar).history(of: payment, today: today)
    }
}
