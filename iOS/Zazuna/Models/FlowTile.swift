//
//  FlowTile.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct FlowTile: Identifiable, Hashable {
    let id: String
    let title: String
    let color: ShareColor
    let marker: FlowMarker
    let amount: MoneyStrings
    let isIncome: Bool
    var period: String?
    var note: String?
    var isClearable = false
    
    var heading: String {
        period.map { "\(title) \($0)" } ?? title
    }
}
