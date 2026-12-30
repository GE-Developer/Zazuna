//
//  AIValueParser.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AIValueParser: Sendable {
    let calendar: Calendar
    
    private let codeLength = 3
    
    init(calendar: Calendar) {
        self.calendar = calendar
    }
    
    func amount(from text: String) -> Decimal? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }),
              let value = Decimal(string: trimmed, locale: .posix), value > 0 else { return nil }
        return value
    }
    
    func code(from text: String) -> String {
        let code = text.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return code.count == codeLength && code.allSatisfy { $0.isASCII && $0.isLetter } ? code : ""
    }
    
    func money(from text: String, currency: String, fallback: String) -> MoneyValue? {
        amount(from: text).map { MoneyValue(amount: $0, code: code(from: currency).nonEmpty ?? fallback) }
    }
    
    func day(from text: String) -> Date? {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, text.count == 10 else { return nil }
        let components = DateComponents(year: parts[0], month: parts[1], day: parts[2])
        guard let date = calendar.date(from: components) else { return nil }
        let check = calendar.dateComponents([.year, .month, .day], from: date)
        guard check.year == parts[0], check.month == parts[1], check.day == parts[2] else { return nil }
        return calendar.startOfDay(for: date)
    }
    
    func isOld(_ day: Date, today: Date, after days: Int) -> Bool {
        (calendar.dateComponents([.day], from: day, to: calendar.startOfDay(for: today)).day ?? 0) > days
    }
}
