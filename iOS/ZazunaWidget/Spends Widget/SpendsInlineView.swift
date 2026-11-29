//
//  SpendsInlineView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct SpendsInlineView: View {
    let vm: SpendsWidgetViewModel
    
    var body: some View {
        IconLabel(title: vm.amount.rounded, image: Image.system.spends)
            .privacySensitive()
            .widgetURL(vm.addURL)
    }
}
