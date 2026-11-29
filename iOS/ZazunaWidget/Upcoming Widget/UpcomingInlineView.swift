//
//  UpcomingInlineView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct UpcomingInlineView: View {
    let item: DueItem
    
    var body: some View {
        IconLabel(title: "\(item.due.name) · \(item.dueText)", image: Image.system.card)
            .widgetURL(item.url)
    }
}
