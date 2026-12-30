//
//  TrendsView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct TrendsView: View {
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var vm = TrendsViewModel()
    @State private var cascade = CascadeClock()
    
    private let customHeight: CGFloat = 32
    
    var body: some View {
        content
            .rootTitle(vm.title)
            .toolbar { toolbar }
            .closableSheet(isPresented: $vm.isShowingBalance, closeTitle: vm.titles.close) { BalanceView() }
            .sheet(isPresented: $vm.isShowingRange, onDismiss: { vm.rangeClosed() }) { rangeSheet }
            .onDayChange { vm.refreshToday() }
            .onChange(of: vm.shares) { vm.keepFocus() }
            .onChange(of: vm.focus.id) { vm.focusChanged() }
            .onChange(of: vm.isKeyStale) { vm.dropStaleKey() }
            .onChange(of: vm.isEmpty) { vm.emptinessChanged() }
            .onChange(of: vm.isPremium) { vm.premiumChanged() }
            .task(id: vm.historyKey) { await vm.loadHistory() }
            .task { vm.refreshAI() }
    }
}

// MARK: - Builder
extension TrendsView {
    private var content: some View {
        List {
            if vm.isBalanceShown {
                BalanceHeader(title: vm.balanceTitle, item: vm.balanceHeader) { vm.openBalance() }
            }
            
            if vm.isEmpty {
                Section {
                    emptyState
                        .listRowSeparator(.hidden)
                }
            } else {
                ControlSection {
                    rangeControls
                } content: {
                    TrendsCard(vm: vm)
                        .redacted(reason: vm.isHistoryLoaded ? [] : .placeholder)
                }
                
                breakdown
                rows
            }
        }
        .compactTopMargin()
        .emptyState(vm.isEmpty && !vm.isBalanceShown) { emptyState }
        .cascade(cascade, key: vm.side)
        .listScreenStyle(glow: Color.zazuna.glow)
    }
    
    private var rangeControls: some View {
        HStack(spacing: Metrics.spaceS) {
            SegmentedPicker(
                title: vm.rangeTitle,
                values: CashflowRange.presets.map { Optional($0) },
                selection: $vm.presetRange,
                label: { $0?.title ?? "" }
            )
            
            customButton
        }
        .padding(.top, rangeSlack)
    }
    
    private var customButton: some View {
        Button(action: { vm.showRange() }) {
            Image.system.calendar
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(vm.isCustom ? Color.zazuna.onAccent : Color.zazuna.mainText)
                .frame(width: Metrics.hitTarget, height: customHeight)
                .background(vm.isCustom ? Color.zazuna.accent : Color.zazuna.groupBackground, in: .capsule)
                .tapArea(height: rangeSlack)
        }
        .buttonStyle(.pressable)
        .pointerHighlight(.capsule)
        .accessibilityLabel(vm.customTitle)
        .accessibilityAddTraits(vm.isCustom ? .isSelected : [])
    }
    
    private var breakdown: some View {
        ControlSection {
            SegmentedPicker(
                title: vm.titles.segment,
                values: CashflowSide.allCases,
                selection: $vm.side,
                label: { $0.title }
            )
        } content: {
            ShareChart(shares: vm.shares, focus: vm.focus)
        }
    }
    
    @ViewBuilder
    private var rows: some View {
        let rows = vm.rows
        
        Section {
            if vm.isWindowLocked {
                lockedLink
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.zazuna.clear)
            } else if !rows.isEmpty {
                ForEach(rows) { row in
                    Button(action: { vm.select(row) }) {
                        FlowRow(item: row)
                            .rowPadding()
                            .contentShape(.rect)
                    }
                    .accessibilityAddTraits(row.isSelected ? .isSelected : [])
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(background(of: row).cascadeFade().animation(.feedback, value: row.isSelected))
                    .cascadeRow()
                }
            } else if vm.isHistoryLoaded {
                emptySide
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.zazuna.clear)
            }
        } footer: {
            footnote
        }
    }
    
    private var lockedLink: some View {
        LinkButton(title: vm.lockedTitle, action: { vm.showPremium() })
            .accessibilityHint(vm.premiumHint)
    }
    
    private var emptySide: some View {
        VStack(spacing: 0) {
            emptySideText
            emptySideLink
        }
        .font(.subheadline)
    }
    
    private var emptySideText: some View {
        Text(vm.emptySideText)
            .foregroundStyle(Color.zazuna.secondaryText)
            .multilineTextAlignment(.center)
    }
    
    private var emptySideLink: some View {
        LinkButton(title: vm.emptySideAddTitle, action: { vm.addToSide() })
    }
    
    @ViewBuilder
    private var footnote: some View {
        if let footnote = vm.footnote {
            Text(footnote)
                .font(.footnote)
                .foregroundStyle(Color.zazuna.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }
    
    private var emptyState: some View {
        EmptyStateView(title: vm.emptyTitle, message: vm.emptyMessage) {
            AddCircleMenu(title: vm.titles.add) {
                ForEach(CategoryKind.allCases) { kind in
                    Button(action: { vm.add(kind) }) {
                        Label {
                            Text(vm.addTitle(of: kind))
                            Text(vm.addHint(of: kind))
                        } icon: {
                            Image.system.flow(kind)
                        }
                    }
                }
            }
        }
    }
    
    private var rangeSheet: some View {
        SheetStack {
            TrendsRangeView(
                span: vm.customSpan,
                current: vm.current,
                historyFirst: vm.historyFirst,
                isPremium: vm.isPremium,
                apply: { vm.apply($0) }
            )
        }
        .presentationDetents([.large])
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            SettingsButton(title: vm.titles.settings)
        }
        
        if vm.isAssistantShown {
            ToolbarItem(placement: .topBarTrailing) {
                AssistantButton(title: vm.assistantTitle, action: { vm.openAssistant() })
            }
        }
    }
}

// MARK: - Logic
extension TrendsView {
    private var rangeSlack: CGFloat {
        (Metrics.hitTarget - customHeight) / 2
    }
    
    private func background(of row: FlowRowItem) -> Color {
        row.isSelected ? Color.zazuna.selection(row.color, isDark: colorScheme == .dark) : Color.zazuna.groupBackground
    }
}
