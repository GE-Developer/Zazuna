//
//  TrendsView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct TrendsView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var vm = TrendsViewModel()
    
    private let customHeight: CGFloat = 32
    
    var body: some View {
        content
            .rootTitle(vm.title)
            .toolbar { toolbar }
            .sheet(isPresented: $vm.isShowingRange, onDismiss: vm.rangeClosed) { rangeSheet }
            .onDayChange(perform: vm.refreshToday)
            .onChange(of: vm.shares) { vm.keepFocus() }
            .onChange(of: vm.focus.id) { vm.focusChanged() }
            .onChange(of: vm.isKeyStale) { vm.dropStaleKey() }
            .onChange(of: vm.isEmpty) { vm.emptinessChanged() }
            .onChange(of: vm.isPremium) { vm.premiumChanged() }
    }
}

// MARK: - Builder
extension TrendsView {
    private var content: some View {
        List {
            Section {
                HStack(spacing: 8) {
                    SegmentedPicker(
                        title: vm.rangeTitle,
                        values: CashflowRange.presets.map(Optional.some),
                        selection: $vm.presetRange,
                        label: { $0?.title ?? "" }
                    )
                    
                    customButton
                }
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(Color.zazuna.clear)
            }
            
            Section {
                TrendsCard(vm: vm)
            }
            
            breakdown
            rows
        }
        .compactTopMargin()
        .emptyState(vm.isEmpty) { emptyState }
        .listScreenStyle(glow: Color.zazuna.glow)
    }
    
    private var customButton: some View {
        Button(action: vm.showRange) {
            Image.system.calendar
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(vm.isCustom ? Color.zazuna.onAccent : Color.zazuna.mainText)
                .frame(width: Metrics.hitTarget, height: customHeight)
                .background(vm.isCustom ? Color.zazuna.accent : Color.zazuna.groupBackground, in: .capsule)
                .tapArea(height: (Metrics.hitTarget - customHeight) / 2)
        }
        .buttonStyle(.plain)
        .pointerHighlight(.capsule)
        .accessibilityLabel(vm.customTitle)
        .accessibilityAddTraits(vm.isCustom ? .isSelected : [])
    }
    
    private var breakdown: some View {
        Section {
            VStack(spacing: Metrics.blockSpacing) {
                SegmentedPicker(
                    title: vm.sideTitle,
                    values: CashflowSide.allCases,
                    selection: $vm.side,
                    label: \.title
                )
                
                ShareChart(shares: vm.shares, focus: vm.focus)
            }
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.zazuna.clear)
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
            } else if rows.isEmpty {
                emptySide
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.zazuna.clear)
            } else {
                ForEach(rows) { row in
                    Button(action: { vm.select(row) }) {
                        FlowRow(item: row)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(background(of: row).animation(.zazuna(reduceMotion: reduceMotion), value: row.isSelected))
                }
            }
        } footer: {
            footnote
        }
    }
    
    private var lockedLink: some View {
        LinkButton(title: vm.lockedTitle, action: vm.showPremium)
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
        LinkButton(title: vm.emptySideAddTitle, action: vm.addToSide)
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
            AddCircleMenu(title: vm.addTitle) {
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
        NavigationStack {
            TrendsRangeView(
                span: vm.customSpan,
                current: vm.current,
                historyFirst: vm.historyFirst,
                isPremium: vm.isPremium,
                apply: vm.apply
            )
        }
        .barStyle()
        .trackedSheet()
        .presentationDetents([.large])
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            SettingsButton(title: vm.settingsTitle)
        }
    }
}

// MARK: - Logic
extension TrendsView {
    private func background(of row: FlowRowItem) -> Color {
        row.isSelected ? Color.zazuna.selection(row.color, isDark: colorScheme == .dark) : Color.zazuna.groupBackground
    }
}
