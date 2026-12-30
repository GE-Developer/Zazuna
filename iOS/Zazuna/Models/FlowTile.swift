//
//  FlowTile.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct FlowTile: Identifiable, Hashable {
    var heading: String {
        period.map { "\(title) \($0)" } ?? title
    }
    
    let id: String
    let title: String
    let color: ShareColor
    let marker: FlowMarker
    let amount: MoneyStrings
    let isIncome: Bool
    let period: String?
    let note: String?
    let isClearable: Bool
    
    init(
        id: String,
        title: String,
        color: ShareColor,
        marker: FlowMarker,
        amount: MoneyStrings,
        isIncome: Bool,
        period: String? = nil,
        note: String? = nil,
        isClearable: Bool = false
    ) {
        self.id = id
        self.title = title
        self.color = color
        self.marker = marker
        self.amount = amount
        self.isIncome = isIncome
        self.period = period
        self.note = note
        self.isClearable = isClearable
    }
}
