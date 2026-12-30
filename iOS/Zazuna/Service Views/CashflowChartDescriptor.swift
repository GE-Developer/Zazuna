//
//  CashflowChartDescriptor.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Accessibility
import SwiftUI

struct CashflowChartDescriptor: AXChartDescriptorRepresentable {
    let title: String
    let summary: String
    let monthTitle: String
    let amountTitle: String
    let incomeTitle: String
    let outflowTitle: String
    let code: String
    let data: CashflowChartData
    let locale: Locale
    
    func makeChartDescriptor() -> AXChartDescriptor {
        AXChartDescriptor(title: title, summary: summary, xAxis: monthAxis, yAxis: amountAxis, additionalAxes: [], series: series)
    }
    
    func updateChartDescriptor(_ descriptor: AXChartDescriptor) {
        descriptor.title = title
        descriptor.summary = summary
        descriptor.xAxis = monthAxis
        descriptor.yAxis = amountAxis
        descriptor.series = series
    }
}

// MARK: - Logic
extension CashflowChartDescriptor {
    private var monthAxis: AXCategoricalDataAxisDescriptor {
        AXCategoricalDataAxisDescriptor(title: monthTitle, categoryOrder: data.names)
    }
    
    private var amountAxis: AXNumericDataAxisDescriptor {
        let money = MoneyFormatter(locale: locale)
        let code = self.code
        
        return AXNumericDataAxisDescriptor(title: amountTitle, range: 0...data.top, gridlinePositions: data.ticks.map(\.value)) { value in
            money.roundedStrings(Decimal(value), code: code).full
        }
    }
    
    private var series: [AXDataSeriesDescriptor] {
        let lines = data.focused.map { [(title, $0)] } ?? [(incomeTitle, data.income), (outflowTitle, data.outflow)]
        
        return lines.map { name, values in
            AXDataSeriesDescriptor(
                name: name,
                isContinuous: false,
                dataPoints: zip(data.names, values).compactMap { name, value in value.map { AXDataPoint(x: name, y: $0) } }
            )
        }
    }
}
