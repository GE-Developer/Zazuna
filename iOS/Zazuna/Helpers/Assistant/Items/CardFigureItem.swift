//
//  CardFigureItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct CardFigureItem: Identifiable, Equatable {
    let id: Int
    let title: String
    let amount: MoneyStrings?
    let text: String
    
    init(id: Int, title: String, amount: MoneyStrings? = nil, text: String = "") {
        self.id = id
        self.title = title
        self.amount = amount
        self.text = text
    }
}
