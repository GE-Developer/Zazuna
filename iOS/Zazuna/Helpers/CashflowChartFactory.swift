//
//  CashflowChartFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct CashflowChartFactory {
    let formatter: CashflowFormatter
    
    private let headroom = 1.04
    private let lockedHeadroom = 1.3
    private let steps: [Double] = [1, 1.5, 2, 2.5, 3, 4, 5, 6, 8, 10]
    private let placeholders: [Double] = [0.46, 0.34, 0.58, 0.42, 0.38, 0.62, 0.52, 0.3, 0.66, 0.44, 0.4, 0.56]
    private let incomeGroup = "income"
    private let outflowGroup = "outflow"
    private let focusGroup = "focus"
    
    func chart(
        of months: [FlowMonth],
        lockedCount: Int,
        focus: FlowFocus?,
        selection: Date?,
        spoken: (FlowMonth) -> String,
        lockedText: String,
        today: Date
    ) -> CashflowChartData {
        let open = months.dropFirst(lockedCount)
        let locked = Array(months.prefix(lockedCount))
        let values = open.flatMap { month in
            focus.map { focus in [month.amount(where: { focus.contains($0) }).double] } ?? [month.income.amount.double, month.outgoing.amount.double]
        }
        let top = top(for: values.max() ?? 0, isLocked: !locked.isEmpty)
        let stride = months.count > 16 ? 3 : (months.count > 7 ? 2 : 1)
        
        return CashflowChartData(
            bars: placeholderBars(of: locked, top: top, groups: focus == nil ? [incomeGroup, outflowGroup] : [focusGroup])
                + open.flatMap { bars(of: $0, focus: focus) },
            months: months.map(\.start),
            axisMonths: axisMonths(of: months),
            labels: months.enumerated()
                .filter { (months.count - 1 - $0.offset) % stride == 0 }
                .map { MonthLabel(month: $0.element.start, text: formatter.shortMonth($0.element.start)) },
            ticks: values.contains { $0 > 0 } ? [top / 2, top].map { AxisTick(value: $0, label: formatter.axis($0)) } : [],
            names: months.map { formatter.monthTitle($0.start, today: today) },
            spoken: locked.map { _ in lockedText } + open.map(spoken),
            income: locked.map { _ in nil } + open.map { $0.income.amount.double },
            outflow: locked.map { _ in nil } + open.map { $0.outgoing.amount.double },
            focused: focus.map { focus in locked.map { _ in nil } + open.map { month in month.amount(where: { focus.contains($0) }).double } },
            top: top,
            lockedMonths: locked.map(\.start),
            lockedTitle: locked.first.flatMap { first in
                locked.last.map { formatter.lockedPeriod(from: first.start, to: $0.start, count: locked.count) }
            },
            selection: selection
        )
    }
    
    func top(for maximum: Double, isLocked: Bool = false) -> Double {
        guard maximum > 0 else { return 1 }
        
        let target = maximum * (isLocked ? lockedHeadroom : headroom)
        let magnitude = pow(10, floor(log10(target)))
        return steps.map { $0 * magnitude }.first { $0 >= target } ?? magnitude * 10
    }
    
    private func bars(of month: FlowMonth, focus: FlowFocus?) -> [CashflowBar] {
        guard let focus else {
            return incomeBars(of: month) + [bar(month.start, group: outflowGroup, value: month.outgoing.amount.double, color: .outflow)]
        }
        
        return [bar(month.start, group: focusGroup, value: month.amount(where: { focus.contains($0) }).double, color: focus.color)]
    }
    
    private func axisMonths(of months: [FlowMonth]) -> [Date] {
        let end = months.last.flatMap { formatter.calendar.date(byAdding: .month, value: 1, to: $0.start) }
        return months.map(\.start) + [end].compactMap(\.self)
    }
    
    private func incomeBars(of month: FlowMonth) -> [CashflowBar] {
        let setAside = min(max(month.setAside, 0), month.income.amount)
        let income = bar(month.start, group: incomeGroup, value: (month.income.amount - setAside).double, color: .income)
        guard setAside > 0 else { return [income] }
        
        return [
            income,
            CashflowBar(
                id: "\(month.start.timeIntervalSince1970)-\(incomeGroup)-saved",
                month: month.start,
                group: incomeGroup,
                value: setAside.double,
                color: .income,
                isSetAside: true
            )
        ]
    }
    
    private func placeholderBars(of months: [FlowMonth], top: Double, groups: [String]) -> [CashflowBar] {
        months.enumerated().flatMap { index, month in
            groups.enumerated().map { offset, group in
                let height = placeholders[(index * 2 + offset) % placeholders.count]
                return bar(month.start, group: group, value: top * height, color: nil)
            }
        }
    }
    
    private func bar(_ month: Date, group: String, value: Double, color: ShareColor?) -> CashflowBar {
        CashflowBar(id: "\(month.timeIntervalSince1970)-\(group)", month: month, group: group, value: value, color: color)
    }
}
