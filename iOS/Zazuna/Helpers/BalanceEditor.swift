//
//  BalanceEditor.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct BalanceEditor {
    typealias Conversion = TotalsCalculator.Conversion
    
    var calendar = Calendar.zazuna
    
    func signed(_ amount: Decimal, isNegative: Bool) -> Decimal {
        isNegative && amount != 0 ? -amount : amount
    }
    
    func record(from draft: BalanceDraft, amount: Decimal, isNegative: Bool, currencyCode: String, now: Date) -> BalanceRecord {
        let value = signed(amount, isNegative: isNegative)
        
        guard var record = draft.record else {
            return BalanceRecord(id: draft.id, amount: value, currencyCode: currencyCode, now: now, calendar: calendar)
        }
        
        record.amount = value
        record.currencyCode = currencyCode
        return record
    }
    
    func difference(
        of draft: BalanceDraft,
        amount: Decimal?,
        isNegative: Bool,
        currencyCode: String,
        baseCode: String,
        convert: Conversion
    ) -> Decimal? {
        guard draft.record == nil, !draft.isStart, let computed = draft.computed, let amount else { return nil }
        
        let typed = signed(amount, isNegative: isNegative)
        let converted = currencyCode == baseCode ? typed : convert(typed, currencyCode)
        return converted.map { $0.rounded(fractionDigits: CurrencyDigits.fractionDigits(of: baseCode)) - computed }
    }
    
    func isPrefill(_ draft: BalanceDraft) -> Bool {
        draft.record == nil && !draft.isStart && draft.amount == draft.computed
    }
    
    func refreshed(_ draft: BalanceDraft, with fresh: BalanceDraft, isUntouched: Bool) -> BalanceDraft? {
        guard
            isUntouched,
            draft.record == nil,
            !draft.isStart,
            !fresh.isStart,
            (fresh.amount, fresh.currencyCode, fresh.isApproximate) != (draft.amount, draft.currencyCode, draft.isApproximate)
        else { return nil }
        
        return BalanceDraft(
            id: draft.id,
            record: nil,
            isStart: false,
            amount: fresh.amount,
            currencyCode: fresh.currencyCode,
            computed: fresh.computed,
            isApproximate: fresh.isApproximate
        )
    }
    
    func recomputed(_ draft: BalanceDraft, with fresh: BalanceDraft) -> BalanceDraft {
        guard draft.record == nil, !draft.isStart, !fresh.isStart else { return draft }
        
        return BalanceDraft(
            id: draft.id,
            record: nil,
            isStart: false,
            amount: draft.amount,
            currencyCode: draft.currencyCode,
            computed: fresh.computed,
            isApproximate: fresh.isApproximate
        )
    }
}
