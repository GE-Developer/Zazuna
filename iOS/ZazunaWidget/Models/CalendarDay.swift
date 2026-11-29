//
//  CalendarDay.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct CalendarDay: Identifiable {
    let date: Date
    let number: Int
    let isToday: Bool
    let isPast: Bool
    let dues: [PaymentDue]
    
    var id: Date { date }
}
