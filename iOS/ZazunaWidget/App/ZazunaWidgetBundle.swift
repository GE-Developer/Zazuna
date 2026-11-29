//
//  ZazunaWidgetBundle.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

@main
struct ZazunaWidgetBundle: WidgetBundle {
    var body: some Widget {
        UpcomingWidget()
        CalendarWidget()
        SpendsWidget()
        NewSpendControl()
    }
}
