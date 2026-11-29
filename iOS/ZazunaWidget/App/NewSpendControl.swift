//
//  NewSpendControl.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct NewSpendControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "NewSpendControl") {
            ControlWidgetButton(action: NewSpendIntent()) {
                Label {
                    Text(L10n("Control.newSpend"))
                } icon: {
                    Image.system.newSpend
                }
            }
        }
        .displayName("Control.newSpend")
        .description("Control.newSpend.message")
    }
}
