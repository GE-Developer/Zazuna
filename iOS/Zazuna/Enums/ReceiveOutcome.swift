//
//  ReceiveOutcome.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum ReceiveOutcome: Hashable {
    case ready(Spend)
    case needsAmount(Spend)
}
