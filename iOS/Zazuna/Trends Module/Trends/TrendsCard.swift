//
//  TrendsCard.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct TrendsCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.layoutDirection) private var layoutDirection
    
    let vm: TrendsViewModel
    
    private let compactHeight: CGFloat = 214
    private let regularHeight: CGFloat = 300
    private let valuesHeight: CGFloat = 44
    private let notedValuesHeight: CGFloat = 60
    private let setAsideOpacity = 0.45
    private let pagerSize: CGFloat = 28
    
    var body: some View {
        content
            .padding(.vertical, 12)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.zazuna.groupBackground)
    }
}

// MARK: - Builder
extension TrendsCard {
    private var content: some View {
        VStack(alignment: .leading, spacing: Metrics.blockSpacing) {
            top
                .padding(.leading, Metrics.cardInset)
                .padding(.trailing, Metrics.cardInset - (Metrics.hitTarget - pagerSize) / 2)
            
            values
                .padding(.horizontal, Metrics.cardInset)
            
            chart
                .padding(.leading, 6)
                .padding(.trailing, 12)
        }
    }
    
    private var top: some View {
        HStack(spacing: 8) {
            ZStack(alignment: .leading) {
                period
                    .animation(.zazuna(reduceMotion: reduceMotion)) { $0.opacity(vm.selectedTitle == nil ? 1 : 0) }
                    .accessibilityHidden(vm.selectedTitle != nil)
                
                selectedMonth
                    .animation(.zazuna(reduceMotion: reduceMotion)) { $0.opacity(vm.selectedTitle == nil ? 0 : 1) }
                    .disabled(vm.selectedTitle == nil)
                    .accessibilityHidden(vm.selectedTitle == nil)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            
            pager
        }
        .frame(minHeight: Metrics.hitTarget)
    }
    
    @ViewBuilder
    private var period: some View {
        if vm.isCustom {
            Button(action: vm.showRange) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    periodText
                    
                    Image.system.expand
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.zazuna.secondaryText)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: Metrics.hitTarget)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .pointerHighlight(.capsule)
            .accessibilityHint(vm.changeRangeHint)
        } else {
            periodText
        }
    }
    
    private var periodText: some View {
        Text(vm.periodTitle)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.zazuna.mainText)
            .fitsOneLine()
            .accessibilityLabel(vm.rangeTitle)
            .accessibilityValue(vm.periodTitle)
    }
    
    private var selectedMonth: some View {
        HStack(spacing: 6) {
            Text(vm.selectedTitle ?? "")
                .font(.headline)
                .foregroundStyle(Color.zazuna.mainText)
                .fitsOneLine()
            
            Button(action: vm.clearSelection) {
                Image.system.close
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .frame(width: pagerSize, height: pagerSize)
                    .background(Color.zazuna.background, in: .circle)
                    .frame(minWidth: Metrics.hitTarget, minHeight: Metrics.hitTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .pointerHighlight(.circle)
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel(vm.closeTitle)
        }
    }
    
    private var pager: some View {
        HStack(spacing: 0) {
            pageButton(vm.isBackLocked ? Image.system.lock : Image.system.back, title: vm.earlierTitle, isEnabled: vm.canGoBack) {
                vm.goBack()
            }
            .keyboardShortcut(earlierKey, modifiers: [])
            .accessibilityValue(vm.isBackLocked ? vm.premiumTitle : "")
            .accessibilityHint(vm.isBackLocked ? vm.premiumHint : "")
            
            pageButton(Image.system.chevron, title: vm.laterTitle, isEnabled: vm.canGoForward) {
                vm.goForward()
            }
            .keyboardShortcut(laterKey, modifiers: [])
        }
    }
    
    @ViewBuilder
    private var values: some View {
        if vm.isWindowLocked {
            LinkButton(title: vm.lockedTitle, action: vm.showPremium)
                .accessibilityHint(vm.premiumHint)
                .frame(height: shownValuesHeight, alignment: .leading)
        } else {
            HStack(alignment: .top, spacing: 12) {
                ForEach(vm.values, content: tile)
            }
            .frame(height: shownValuesHeight, alignment: .top)
        }
    }
    
    private var chart: some View {
        let data = vm.chart
        
        return CashflowChart(
            data: data,
            descriptor: CashflowChartDescriptor(
                title: vm.chartTitle,
                summary: vm.summary,
                monthTitle: vm.monthAxisTitle,
                amountTitle: vm.amountAxisTitle,
                incomeTitle: vm.incomeTitle,
                outflowTitle: vm.outflowTitle,
                code: vm.code,
                data: data,
                locale: vm.locale
            ),
            lockedText: vm.lockedText,
            lockedHint: vm.premiumHint,
            lockedLabel: vm.lockedLabel,
            emptyText: vm.emptyChartText,
            tap: vm.tap,
            unlock: vm.showPremium
        )
        .animation(.zazuna(reduceMotion: reduceMotion), value: data.selection)
        .id(vm.windowID)
        .transition(.opacity)
        .frame(height: horizontalSizeClass == .regular ? regularHeight : compactHeight)
        .animation(.zazuna(reduceMotion: reduceMotion), value: vm.windowID)
    }
    
    private func pageButton(_ image: Image, title: String, isEnabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            image
                .font(.caption.weight(.bold))
                .foregroundStyle(Color.zazuna.mainText)
                .frame(width: pagerSize, height: pagerSize)
                .background(Color.zazuna.background, in: .circle)
                .frame(minWidth: Metrics.hitTarget, minHeight: Metrics.hitTarget)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .pointerHighlight(.circle)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.35)
        .accessibilityLabel(title)
    }
    
    @ViewBuilder
    private func tile(_ tile: FlowTile) -> some View {
        if tile.isClearable {
            Button(action: vm.clearFocus) {
                tileLabel(tile)
            }
            .buttonStyle(.plain)
            .accessibilityHint(vm.clearTitle)
        } else {
            tileLabel(tile)
        }
    }
    
    private func tileLabel(_ tile: FlowTile) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                FlowMarkerView(marker: tile.marker, color: tile.color)
                
                Text(tile.heading)
                    .fitsOneLine()
                
                if tile.isClearable {
                    Image.system.close
                        .font(.caption2.weight(.bold))
                        .accessibilityHidden(true)
                }
            }
            .font(.footnote.weight(.medium))
            .foregroundStyle(Color.zazuna.secondaryText)
            
            MoneyLabel(money: tile.amount)
                .font(.headline)
                .fontDesign(.monospaced)
                .foregroundStyle(tile.isIncome ? Color.zazuna.income : Color.zazuna.mainText)
            
            if let note = tile.note {
                HStack(spacing: 6) {
                    FlowMarkerView(marker: tile.marker, color: tile.color)
                        .opacity(setAsideOpacity)
                    
                    Text(note)
                        .fitsOneLine()
                }
                .font(.caption)
                .foregroundStyle(Color.zazuna.secondaryText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Logic
extension TrendsCard {
    private var earlierKey: KeyEquivalent {
        layoutDirection == .rightToLeft ? .rightArrow : .leftArrow
    }
    
    private var laterKey: KeyEquivalent {
        layoutDirection == .rightToLeft ? .leftArrow : .rightArrow
    }
    
    private var shownValuesHeight: CGFloat {
        vm.hasSetAside ? notedValuesHeight : valuesHeight
    }
}
