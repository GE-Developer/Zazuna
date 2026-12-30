//
//  SignalFinder.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SignalFinder {
    struct Rise {
        let payment: Payment
        let before: Decimal
        let now: Decimal
        let day: Date
    }
    
    private struct Purchase: Hashable {
        let day: Date
        let amount: Decimal
        let code: String
        let place: String
    }
    
    let snapshot: AssistantSnapshot
    
    static let days = 90
    
    static func start(today: Date, calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: today)) ?? today
    }
    
    // MARK: - Search
    
    func rises(in payments: [Payment]) -> [Rise] {
        let since = Self.start(today: snapshot.today, calendar: snapshot.calendar)
        return rises(in: payments) { $0 > since }
    }
    
    func rises(in payments: [Payment], within interval: DateInterval) -> [Rise] {
        rises(in: payments) { interval.start <= $0 && $0 < interval.end }
    }
    
    func twins(in payments: [Payment]) -> [[Payment]] {
        Dictionary(grouping: payments) { $0.name.lettersKey }
            .filter { !$0.key.isEmpty && $0.value.count > 1 }
            .sorted { $0.key < $1.key }
            .map(\.value)
    }
    
    func repeats() -> [[Spend]] {
        let since = Self.start(today: snapshot.today, calendar: snapshot.calendar)
        let recent = snapshot.spends.filter { $0.day >= since && !$0.note.lettersKey.isEmpty }
        
        return Dictionary(grouping: recent) { spend in
            Purchase(day: snapshot.calendar.startOfDay(for: spend.day), amount: spend.amount, code: spend.currencyCode, place: spend.note.lettersKey)
        }
        .filter { $0.value.count > 1 }
        .sorted { ($0.key.day, $1.key.place) > ($1.key.day, $0.key.place) }
        .map(\.value)
    }
    
    // MARK: - Facts
    
    @discardableResult
    func add(_ rises: [Rise], to section: inout ResultSection) -> [Int] {
        rises.compactMap { rise in
            guard let row = AssistantResults.add(row(of: rise.payment), to: &section) else { return nil }
            
            let code = rise.payment.currencyCode
            section.facts.append(ResultFact(row: row, label: "price before", value: AssistantResults.money(rise.before, code: code)))
            section.facts.append(ResultFact(row: row, label: "price now", value: AssistantResults.money(rise.now, code: code)))
            section.facts.append(ResultFact(row: row, label: "price above the previous price by", value: AssistantResults.money(rise.now - rise.before, code: code)))
            section.facts.append(ResultFact(row: row, label: "price changed on", value: .day(snapshot.calendar.dayString(from: rise.day))))
            return row
        }
    }
    
    @discardableResult
    func add(_ twins: [[Payment]], to section: inout ResultSection) -> [Int] {
        twins.compactMap { twin in
            guard
                let first = twin.first,
                let row = AssistantResults.add(row(of: first), to: &section)
            else { return nil }
            
            section.facts.append(ResultFact(row: row, label: "possible double charge, times listed", value: .count(twin.count)))
            return row
        }
    }
    
    // MARK: - Helpers
    
    private func rises(in payments: [Payment], on isCounted: (Date) -> Bool) -> [Rise] {
        payments.compactMap { payment in
            guard
                let latest = payment.pastPrices.filter({ isCounted($0.end) }).max(by: { $0.end < $1.end }),
                let before = latest.amount,
                let now = payment.plannedPrice(on: latest.end),
                before < now
            else { return nil }
            
            return Rise(payment: payment, before: before, now: now, day: latest.end)
        }
    }
    
    private func row(of payment: Payment) -> ResultRow {
        ResultRow(name: payment.name, codes: [KindCode(payment.kind).rawValue])
    }
}
