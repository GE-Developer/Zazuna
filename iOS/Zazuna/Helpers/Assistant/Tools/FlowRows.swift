//
//  FlowRows.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct FlowRows {
    struct Entry {
        let flows: [Outlook.Flow]
        let codes: [String]
        let isIncome: Bool
        
        var total: Decimal {
            flows.compactMap(\.baseAmount).reduce(0, +)
        }
        
        fileprivate var order: (Date, String, String) {
            (flows[0].date, flows[0].name, flows[0].itemID.uuidString)
        }
    }
    
    let snapshot: AssistantSnapshot
    
    func entries(of flows: [Outlook.Flow], isIncome: Bool = false, codes: (Outlook.Flow) -> [String]) -> [Entry] {
        Dictionary(grouping: flows) { [$0.itemID.uuidString] + codes($0) }
            .values
            .map { Entry(flows: $0, codes: codes($0[0]), isIncome: isIncome) }
            .sorted { $0.order < $1.order }
    }
    
    @discardableResult
    func add(_ entries: [Entry], to section: inout ResultSection) -> [(row: Int, amount: Decimal)] {
        entries.sorted { $0.order < $1.order }.compactMap { add($0, to: &section) }
    }
    
    func refs(charges: [Outlook.Flow], incomes: [Outlook.Flow]) -> [TargetRef] {
        let calendar = snapshot.calendar
        let due = charges.map { flow in (flow: flow, ref: TargetRef.charge(payment: flow.itemID, day: calendar.dayString(from: flow.date))) }
        let expected = incomes.map { flow in (flow: flow, ref: TargetRef.expected(plan: flow.itemID, day: calendar.dayString(from: flow.date))) }
        return (due + expected).sorted { ($0.flow.date, $0.flow.name) < ($1.flow.date, $1.flow.name) }.map(\.ref)
    }
    
    private func add(_ entry: Entry, to section: inout ResultSection) -> (row: Int, amount: Decimal)? {
        let first = entry.flows[0]
        guard let row = AssistantResults.add(ResultRow(name: first.name, codes: entry.codes), to: &section, merges: false) else { return nil }
        
        let isRepeated = entry.flows.count > 1
        let next = entry.isIncome ? "next income" : "next charge"
        let dayLabel = isRepeated ? next + " on" : entry.isIncome ? "expected on" : "due on"
        let money = { (amount: Decimal, label: String) in AssistantResults.money(amount, code: first.currencyCode, label: label, row: row, currency: snapshot.currency) }
        
        section.facts.append(ResultFact(row: row, label: dayLabel, value: .day(snapshot.calendar.dayString(from: first.date))))
        section.facts += first.amount.map { money($0, isRepeated ? next : "amount") } ?? []
        if isRepeated {
            let amounts = entry.flows.compactMap(\.amount)
            section.facts.append(ResultFact(row: row, label: "times", value: .count(entry.flows.count)))
            section.facts += amounts.isEmpty ? [] : money(amounts.reduce(0, +), "total")
        }
        return entry.flows.compactMap(\.baseAmount).max().map { (row: row, amount: $0) }
    }
}
