//
//  Convertible.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

protocol Convertible {
    var amount: Decimal { get }
    var currencyCode: String { get }
    var snapshotAmount: Decimal? { get }
    var snapshotCode: String? { get }
}
