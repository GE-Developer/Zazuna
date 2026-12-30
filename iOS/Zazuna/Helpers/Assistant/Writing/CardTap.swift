//
//  CardTap.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum CardTap: Equatable, Sendable {
    case row(Int)
    case tick(Int)
    case all
    case goal(row: Int, goalID: UUID?)
    case turnOnBalance
}
