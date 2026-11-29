//
//  CalendarWidget.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct CalendarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CalendarWidget", provider: WidgetProvider()) { entry in
            CalendarWidgetView(entry: entry)
                .language(LanguageManager.shared)
        }
        .configurationDisplayName(L10n("Widget.Calendar.title"))
        .description(L10n("Widget.Calendar.message"))
        .supportedFamilies([.systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}
