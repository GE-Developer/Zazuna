//
//  OwnerPersonRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct OwnerPersonRow: View {
    let item: OwnerPersonItem
    
    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.accessibilityLabel)
            .listRowBackground(background)
    }
}

// MARK: - Builder
extension OwnerPersonRow {
    private var content: some View {
        HStack(spacing: Metrics.spaceXS) {
            Text(item.place)
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(secondaryColor)
                .frame(minWidth: Metrics.spaceXL, alignment: .leading)
            
            ListRow(height: .avatar, valueShare: Metrics.moneyShare) {
                icon
                    .foregroundStyle(secondaryColor)
            } title: {
                RowTitles(title: item.title, subtitle: item.subtitle, titleColor: mainColor, subtitleColor: secondaryColor, lines: nil)
            } value: {
                if let cost = item.cost {
                    RowValue(money: cost, subtitle: item.tokens, moneyColor: mainColor, subtitleColor: secondaryColor)
                }
            }
        }
    }
    
    @ViewBuilder
    private var icon: some View {
        switch item.plan {
        case .premium, .ultra:
            PremiumSymbol()
        case .gift:
            Image.system.gift
                .imageScale(.large)
        case nil:
            Image.system.member
                .imageScale(.large)
        }
    }
    
    @ViewBuilder
    private var background: some View {
        if item.isSubscribed {
            PremiumShine(isFaceted: item.plan == .ultra)
        } else {
            Color.zazuna.groupBackground
        }
    }
}

// MARK: - Logic
extension OwnerPersonRow {
    private var mainColor: Color {
        item.isSubscribed ? Color.zazuna.onAccent : Color.zazuna.mainText
    }
    
    private var secondaryColor: Color {
        item.isSubscribed ? Color.zazuna.onAccent : Color.zazuna.secondaryText
    }
}
