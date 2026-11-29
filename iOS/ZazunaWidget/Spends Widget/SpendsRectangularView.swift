//
//  SpendsRectangularView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct SpendsRectangularView: View {
    let vm: SpendsWidgetViewModel
    
    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .widgetURL(vm.addURL)
    }
}

// MARK: - Builder
extension SpendsRectangularView {
    private var content: some View {
        VStack(alignment: .leading, spacing: 1) {
            IconLabel(title: vm.title, image: Image.system.spends)
            .font(.headline)
            .fitsOneLine()
            .widgetAccentable()
            MoneyLabel(money: vm.amount)
                .font(.body.weight(.semibold))
                .privacySensitive()
            FittingText(text: vm.totalText, shortText: vm.totalShortText, money: vm.totalMoney)
                .font(.footnote)
                .privacySensitive()
        }
    }
}
