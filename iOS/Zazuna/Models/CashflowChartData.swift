//
//  CashflowChartData.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct CashflowChartData: Equatable {
    var bars: [CashflowBar] = []
    var months: [Date] = []
    var axisMonths: [Date] = []
    var labels: [MonthLabel] = []
    var ticks: [AxisTick] = []
    var names: [String] = []
    var spoken: [String] = []
    var income: [Double?] = []
    var outflow: [Double?] = []
    var focused: [Double?]?
    var top: Double = 1
    var lockedMonths: [Date] = []
    var lockedTitle: String?
    var selection: Date?
    
    var isEmpty: Bool {
        lockedMonths.isEmpty && !bars.contains { $0.value > 0 }
    }
}
