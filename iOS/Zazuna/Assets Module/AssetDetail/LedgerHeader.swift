//
//  LedgerHeader.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct LedgerHeader: View {
    @Bindable var vm: AssetDetailViewModel
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension LedgerHeader {
    private var content: some View {
        CostHeader(
            title: vm.headerTitle,
            amount: vm.headerAmount,
            shares: vm.shares,
            focus: vm.focus,
            amountColor: vm.isHeaderIncome ? Color.zazuna.income : Color.zazuna.mainText,
            amountValue: vm.headerValue
        ) {
            VStack(spacing: Metrics.blockSpacing) {
                periodMenu
                tiles
            }
        } footer: {
            footer
        }
        .clearRow(top: Metrics.spaceL)
    }
    
    private var periodMenu: some View {
        Menu {
            Picker(vm.periodTitle, selection: $vm.period) {
                Section {
                    ForEach(vm.months, id: \.self) { month in
                        Text(vm.title(ofMonth: month)).tag(LedgerPeriod.month(month))
                    }
                }
                
                Section {
                    ForEach(vm.years, id: \.self) { year in
                        Text(vm.title(ofYear: year)).tag(LedgerPeriod.year(year))
                    }
                }
                
                Text(vm.allTimeTitle).tag(LedgerPeriod.all)
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            CostCaption(title: vm.headerTitle, isExpandable: true)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .pointerHighlight(.capsule)
        .accessibilityHint(vm.periodHint)
    }
    
    @ViewBuilder
    private var tiles: some View {
        if vm.showsTiles {
            HStack(spacing: Metrics.spaceS) {
                tile(.income)
                tile(.expense)
            }
        }
    }
    
    private var footer: some View {
        VStack(spacing: Metrics.spaceXS) {
            if let trend = vm.trend {
                trendText(trend)
                
                if let detail = trend.detail {
                    Text(detail)
                }
                
                if let note = trend.note {
                    Text(note)
                }
            }
            
            excludedLine
        }
    }
    
    private var excludedLine: some View {
        ZStack {
            Text(verbatim: " ")
                .hidden()
            
            CostFooter(note: vm.excludedText)
        }
    }
    
    private func tile(_ kind: AssetEntryKind) -> some View {
        LedgerTile(
            title: vm.title(of: kind),
            amount: vm.tileAmount(kind),
            value: vm.tileValue(kind),
            hint: vm.tileHint(kind),
            isIncome: kind == .income,
            isSelected: vm.isSelected(kind),
            isDimmed: vm.isDimmed(kind),
            action: { vm.select(kind) }
        )
    }
    
    private func trendText(_ trend: LedgerTrendText) -> Text {
        Text(trend.lead + " ")
            + Text(trend.money)
                .monospacedDigit()
                .foregroundStyle(trend.isIncome ? Color.zazuna.income : Color.zazuna.mainText)
            + Text(trend.tail.map { " " + $0 } ?? "")
    }
}
