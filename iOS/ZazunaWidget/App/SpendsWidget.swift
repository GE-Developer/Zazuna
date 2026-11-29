//
//  SpendsWidget.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct SpendsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SpendsWidget", provider: WidgetProvider()) { entry in
            SpendsWidgetView(entry: entry)
                .language(LanguageManager.shared)
        }
        .configurationDisplayName(L10n("Widget.Spends.title"))
        .description(L10n("Widget.Spends.message"))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}
