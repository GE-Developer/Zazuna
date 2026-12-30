//
//  ReceiptFiller.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ReceiptFiller: Sendable {
    let knownCodes: Set<String>
    let calendar: Calendar
    
    private let parser: AIValueParser
    private let oldAfterDays = 60
    
    init(knownCodes: Set<String>, calendar: Calendar) {
        self.knownCodes = knownCodes
        self.calendar = calendar
        parser = AIValueParser(calendar: calendar)
    }
    
    func fill(_ scan: ReceiptScan, state: ReceiptFormState, categories: [Int: UUID], today: Date) -> ReceiptFill {
        var fill = ReceiptFill()
        let start = calendar.startOfDay(for: today)
        
        if !state.isAmountTouched {
            fill.amount = parser.amount(from: scan.total)
            if fill.amount == nil || scan.unsure.contains(.amount) {
                fill.marks.insert(.amount)
            }
        }
        
        if !state.isCurrencyTouched {
            let code = scan.currency.uppercased()
            if knownCodes.contains(code) {
                fill.currencyCode = code
            }
            fill.currencyOptions = unique(scan.options(for: "currency").map { $0.uppercased() }.filter { knownCodes.contains($0) })
            if fill.currencyCode == nil || scan.unsure.contains(.currency) || fill.currencyOptions.count > 1 {
                fill.marks.insert(.currency)
            }
            if fill.currencyOptions.count < 2 {
                fill.currencyOptions = []
            }
        }
        
        if !state.isDayTouched {
            fill.day = parser.day(from: scan.date).flatMap { $0 <= start ? $0 : nil }
            fill.dateOptions = unique(scan.options(for: "date").compactMap { parser.day(from: $0) }.filter { $0 <= start })
            let isOld = fill.day.map { parser.isOld($0, today: start, after: oldAfterDays) } ?? false
            if fill.day == nil || isOld || scan.unsure.contains(.date) || fill.dateOptions.count > 1 {
                fill.marks.insert(.date)
            }
            if fill.dateOptions.count < 2 {
                fill.dateOptions = []
            }
        }
        
        if !state.isCategoryTouched, let id = categories[scan.category] {
            fill.categoryID = id
            if scan.unsure.contains(.category) {
                fill.marks.insert(.category)
            }
        }
        
        let merchant = scan.merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        if !state.isNoteTouched, !merchant.isEmpty {
            fill.note = merchant
        }
        return fill
    }
    
    private func unique<Value: Hashable>(_ values: [Value]) -> [Value] {
        var seen = Set<Value>()
        return values.filter { seen.insert($0).inserted }
    }
}

extension ReceiptScan {
    func options(for field: String) -> [String] {
        choices.first { $0.field == field }?.options ?? []
    }
}
