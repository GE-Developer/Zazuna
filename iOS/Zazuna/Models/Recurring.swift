//
//  Recurring.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

protocol Recurring {
    var cycle: BillingCycle { get }
    var firstDate: Date { get }
    var lastDate: Date? { get }
    
    func isPaused(on date: Date) -> Bool
}
