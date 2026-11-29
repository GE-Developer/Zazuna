//
//  UpcomingWidget.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct UpcomingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "UpcomingWidget", provider: WidgetProvider()) { entry in
            UpcomingWidgetView(entry: entry)
                .language(LanguageManager.shared)
        }
        .configurationDisplayName(L10n("Widget.Upcoming.title"))
        .description(L10n("Widget.Upcoming.message"))
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .systemLarge,
            .systemExtraLarge,
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline
        ])
        .contentMarginsDisabled()
    }
}
