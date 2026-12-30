//
//  CalendarDay.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct CalendarDay: Identifiable {
    var id: Date { date }
    
    let date: Date
    let number: Int
    let isToday: Bool
    let isPast: Bool
    let dues: [PaymentDue]
}
