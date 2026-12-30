//
//  UpcomingMediumView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct UpcomingMediumView: View {
    let vm: UpcomingWidgetViewModel
    
    private let rows = 3
    
    var body: some View {
        content
            .padding(Metrics.widgetInset)
            .widgetURL(vm.paymentsURL)
    }
}

// MARK: - Builder
extension UpcomingMediumView {
    private var content: some View {
        GeometryReader { geometry in
            HStack(spacing: Metrics.widgetInset) {
                summary
                    .frame(width: geometry.size.width * 0.34)
                DueList(items: Array(vm.items.prefix(rows)), rows: rows)
            }
        }
    }
    
    private var summary: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceXS) {
            Text(vm.leftTitle)
                .font(.caption.weight(.medium))
                .lineLimit(3)
            Spacer(minLength: 0)
            MoneyLabel(money: vm.leftAmount)
                .font(.title2.bold())
                .fontDesign(.rounded)
                .privacySensitive()
                .widgetAccentable()
            
            if vm.hasProgress {
                ProgressLine(fraction: vm.fraction)
            }
            
            if let progressText = vm.progressText {
                Text(progressText)
                    .font(.caption2.weight(.medium))
                    .lineLimit(2)
            }
        }
        .foregroundStyle(Color.zazuna.mainText)
        .padding(.leading, Metrics.widgetTextInset)
        .padding(.vertical, Metrics.widgetTextInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
