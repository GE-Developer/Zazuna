//
//  BalanceState.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct BalanceState: Equatable, Sendable {
    let baseCode: String
    let summary: BalanceSummary?
    let widget: WidgetBalance?
    let movement: BalanceMovement?
}
