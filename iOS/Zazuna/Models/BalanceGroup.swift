//
//  BalanceGroup.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct BalanceGroup: Identifiable, Hashable {
    let id: String
    let title: String
    let items: [BalanceRowItem]
}
