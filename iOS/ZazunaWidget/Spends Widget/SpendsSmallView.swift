//
//  SpendsSmallView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct SpendsSmallView: View {
    @Environment(\.widgetContentMargins) private var margins
    
    let vm: SpendsWidgetViewModel
    
    var body: some View {
        content
            .padding(margins)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .widgetURL(vm.addURL)
    }
}

// MARK: - Builder
extension SpendsSmallView {
    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                if let balance = vm.balance {
                    BalanceBlock(title: vm.balanceTitle, amount: balance)
                } else {
                    Image.system.spends
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(Color.zazuna.accent)
                        .widgetAccentable()
                }
                
                Spacer()
                AddBadge(title: vm.addTitle)
            }
            
            Spacer(minLength: Metrics.spaceXS)
            SpendsSummary(vm: vm, amountFont: .title.bold())
        }
    }
}
