//
//  CashflowChart.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Charts
import SwiftUI

struct CashflowChart: View {
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    let data: CashflowChartData
    let descriptor: CashflowChartDescriptor
    let emptyText: String
    let controls: CashflowChartControls
    
    private let setAsideOpacity = 0.45
    private let barRadius: CGFloat = 3
    private let capsuleInset: CGFloat = 8
    private let hitInset: CGFloat = 8
    private let narrowGroupWidth: CGFloat = 44
    private let narrowMonths = 2
    private let regularNarrowMonths = 4
    
    var body: some View {
        content
            .accessibilityChartDescriptor(descriptor)
    }
}

// MARK: - Builder
extension CashflowChart {
    private var content: some View {
        Chart(data.bars) { bar in
            BarMark(
                x: .value(descriptor.monthTitle, bar.month, unit: .month),
                y: .value(descriptor.amountTitle, bar.value)
            )
            .position(by: .value(descriptor.monthTitle, bar.group), span: groupSpan)
            .foregroundStyle(color(of: bar))
            .opacity(opacity(of: bar))
            .cornerRadius(barRadius)
        }
        .chartYScale(domain: 0...data.top)
        .chartXAxis { monthAxis }
        .chartYAxis { amountAxis }
        .chartLegend(.hidden)
        .chartOverlay { overlay($0) }
    }
    
    private var monthAxis: some AxisContent {
        AxisMarks(values: data.axisMonths) { value in
            if let label = label(at: value.index) {
                AxisValueLabel(centered: true) {
                    monthLabel(label)
                }
            }
        }
    }
    
    @AxisContentBuilder
    private var amountAxis: some AxisContent {
        AxisMarks(position: .trailing, values: [0] + data.ticks.map(\.value)) { value in
            AxisGridLine(stroke: StrokeStyle(lineWidth: value.index == 0 ? 1 : 0.6))
                .foregroundStyle(Color.zazuna.timeline)
        }
        
        AxisMarks(position: .trailing, values: data.ticks.map(\.value)) { value in
            AxisValueLabel {
                Text(data.ticks[value.index].label)
                    .font(.caption2)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .fitsOneLine()
            }
        }
    }
    
    private func overlay(_ proxy: ChartProxy) -> some View {
        GeometryReader { geometry in
            let frame = proxy.plotFrame.map { geometry[$0] } ?? .zero
            
            ZStack(alignment: .topLeading) {
                Rectangle()
                    .fill(Color.zazuna.clear)
                    .contentShape(.rect)
                    .gesture(SpatialTapGesture().onEnded { select(at: $0.location, proxy: proxy, frame: frame) })
                    .accessibilityHidden(true)
                
                ForEach(Array(data.months.enumerated()), id: \.offset) { index, month in
                    monthElement(index, month: month, proxy: proxy, frame: frame)
                }
                
                if data.isEmpty {
                    emptyLabel
                        .frame(width: frame.width, height: frame.height)
                        .offset(x: frame.minX, y: frame.minY)
                }
                
                lockedCapsule(proxy: proxy, frame: frame)
            }
        }
    }
    
    private var emptyLabel: some View {
        Text(emptyText)
            .font(.footnote)
            .foregroundStyle(Color.zazuna.secondaryText)
            .multilineTextAlignment(.center)
            .allowsHitTesting(false)
    }
    
    @ViewBuilder
    private func lockedCapsule(proxy: ChartProxy, frame: CGRect) -> some View {
        if
            let lockedText = controls.lockedText,
            let first = data.lockedMonths.first.flatMap({ proxy.position(forX: $0) }),
            let last = data.lockedMonths.last.flatMap({ proxy.position(forX: $0) })
        {
            let center = (first + last + columnWidth(in: frame)) / 2
            let width = frame.width
            
            Button(action: controls.unlock) {
                HStack(spacing: Metrics.spaceXS) {
                    Image.system.lock
                        .font(.caption2.weight(.bold))
                        .accessibilityHidden(true)
                    Text(lockedText)
                        .fitsOneLine()
                    Image.system.chevron
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color.zazuna.secondaryText)
                        .accessibilityHidden(true)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.zazuna.mainText)
                .capsuleBackground(Color.zazuna.background)
                .tapArea(height: hitInset)
            }
            .buttonStyle(.pressable)
            .pointerHighlight(.capsule)
            .accessibilityLabel(controls.lockedLabel)
            .accessibilityHint(controls.lockedHint)
            .alignmentGuide(.leading) { -min(max(center - $0.width / 2, 0), max(width - $0.width, 0)) }
            .frame(width: frame.width, alignment: .leading)
            .offset(x: frame.minX, y: frame.minY + capsuleInset)
        }
    }
    
    @ViewBuilder
    private func monthElement(_ index: Int, month: Date, proxy: ChartProxy, frame: CGRect) -> some View {
        if let x = proxy.position(forX: month) {
            Color.zazuna.clear
                .frame(width: columnWidth(in: frame), height: frame.height)
                .position(x: frame.minX + x + columnWidth(in: frame) / 2, y: frame.midY)
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityLabel(data.names.indices.contains(index) ? data.names[index] : "")
                .accessibilityValue(data.spoken.indices.contains(index) ? data.spoken[index] : "")
                .accessibilityAddTraits(month == data.selection ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction { controls.tap(month) }
        }
    }
    
    private func monthLabel(_ label: MonthLabel) -> some View {
        Text(label.text)
            .font(.caption)
            .fontWeight(label.month == data.selection ? .semibold : .regular)
            .foregroundStyle(label.month == data.selection ? Color.zazuna.mainText : Color.zazuna.secondaryText)
            .fitsOneLine()
    }
}

// MARK: - Logic
extension CashflowChart {
    private var dimming: Double {
        contrast == .increased ? Metrics.contrastDimming : Metrics.markDimming
    }
    
    private var groupSpan: MarkDimension {
        data.months.count > (horizontalSizeClass == .regular ? regularNarrowMonths : narrowMonths) ? .automatic : .fixed(narrowGroupWidth)
    }
    
    private func color(of bar: CashflowBar) -> Color {
        bar.color.map { Color.zazuna.share($0) } ?? Color.zazuna.timeline
    }
    
    private func label(at index: Int) -> MonthLabel? {
        guard data.axisMonths.indices.contains(index) else { return nil }
        
        let month = data.axisMonths[index]
        return data.labels.first { $0.month == month }
    }
    
    private func columnWidth(in frame: CGRect) -> CGFloat {
        frame.width / CGFloat(max(data.months.count, 1))
    }
    
    private func opacity(of bar: CashflowBar) -> Double {
        (isDimmed(bar) ? dimming : 1) * (bar.isSetAside ? setAsideOpacity : 1)
    }
    
    private func isDimmed(_ bar: CashflowBar) -> Bool {
        data.selection.map { $0 != bar.month } ?? false
    }
    
    private func select(at location: CGPoint, proxy: ChartProxy, frame: CGRect) {
        guard frame.contains(location), let date: Date = proxy.value(atX: location.x - frame.minX) else { return }
        controls.tap(date)
    }
}
