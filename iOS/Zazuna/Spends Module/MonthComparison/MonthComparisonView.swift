//
//  MonthComparisonView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct MonthComparisonView: View {
    @State private var vm: MonthComparisonViewModel
    
    init(month: Date) {
        _vm = State(initialValue: MonthComparisonViewModel(month: month))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
    }
}

// MARK: - Builder
extension MonthComparisonView {
    private var content: some View {
        List {
            header
            
            if vm.hasPrevious {
                rows(vm.rows)
            } else {
                emptyState
            }
        }
        .compactTopMargin()
        .listScreenStyle(glow: Color.zazuna.glow)
    }
    
    private var header: some View {
        Section {
            CostHeader(title: vm.totalTitle, amount: vm.totalAmount) {
                CostCaption(title: vm.totalTitle)
            } footer: {
                Text(vm.footer ?? "")
                    .accessibilityHidden(vm.footer == nil)
            }
            .clearRow(top: Metrics.heroTop)
        }
    }
    
    @ViewBuilder
    private func rows(_ rows: [ComparisonRow]) -> some View {
        Section {
            ForEach(rows.filter(\.isRegular)) { row($0) }
            ForEach(rows.filter { !$0.isRegular }) { row($0) }
        }
    }
    
    private var emptyState: some View {
        EmptyStateView(image: Image.system.compare, title: vm.emptyTitle, message: vm.emptyMessage)
    }
    
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            MonthMenu(
                title: vm.titles.month,
                months: vm.months,
                selection: $vm.month,
                label: { vm.title(of: $0) }
            )
        }
    }
    
    private func row(_ row: ComparisonRow) -> some View {
        ListRow(height: .lines, valueShare: Metrics.moneyShare) {
            TintedIcon(image: icon(of: row), color: row.color)
        } title: {
            Text(row.title)
                .fontWeight(.medium)
                .foregroundStyle(Color.zazuna.mainText)
                .lineLimit(2)
        } value: {
            RowValue(money: row.amount, subtitle: row.change, subtitleFont: .subheadline.monospacedDigit())
        }
        .accessibilityElement(children: .combine)
        .listRowBackground(Color.zazuna.groupBackground)
    }
}

// MARK: - Logic
extension MonthComparisonView {
    private func icon(of row: ComparisonRow) -> Image {
        row.isRegular ? Image.system.recurring : Image.system.category(row.category)
    }
}
