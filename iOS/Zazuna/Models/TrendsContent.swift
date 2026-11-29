//
//  TrendsContent.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct TrendsContent {
    var chart = CashflowChartData()
    var values: [FlowTile] = []
    var shares: [CostShare] = []
    var rows: [FlowRowItem] = []
    var omitted = CostSummary()
    var title = ""
    var summary = ""
    var isLocked = false
}
