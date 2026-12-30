//
//  UpcomingLargeView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct UpcomingLargeView: View {
    let vm: UpcomingWidgetViewModel
    
    private let rows = 5
    
    var body: some View {
        content
            .widgetURL(vm.paymentsURL)
    }
}

// MARK: - Builder
extension UpcomingLargeView {
    private var content: some View {
        VStack(spacing: Metrics.widgetInset) {
            summary
            DueList(items: vm.items, rows: rows)
        }
    }
    
    private var summary: some View {
        HStack(spacing: Metrics.spaceM) {
            VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
                FittingText(text: vm.leftTitle, shortText: vm.leftShortTitle)
                    .font(.footnote.weight(.medium))
                MoneyLabel(money: vm.leftAmount)
                    .font(.largeTitle.bold())
                    .fontDesign(.rounded)
                    .privacySensitive()
                    .widgetAccentable()
                
                if let progressText = vm.progressText {
                    Text(progressText)
                        .font(.caption.weight(.medium))
                        .lineLimit(2)
                }
            }
            
            Spacer(minLength: 0)
            
            if vm.hasProgress {
                ProgressRing(fraction: vm.fraction, text: vm.countText)
            }
        }
        .foregroundStyle(Color.zazuna.mainText)
        .padding(.horizontal, Metrics.widgetTextInset)
        .padding(.top, Metrics.widgetTextInset)
        .accessibilityElement(children: .combine)
    }
}
