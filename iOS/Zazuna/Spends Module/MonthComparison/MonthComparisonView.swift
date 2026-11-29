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
        .listScreenStyle(glow: Color.zazuna.glow)
    }
    
    private var header: some View {
        Section {
            CostHeader(title: vm.totalTitle, amount: vm.totalAmount) {
                CostCaption(title: vm.totalTitle)
            } footer: {
                if let footer = vm.footer {
                    Text(footer)
                }
            }
        }
    }
    
    @ViewBuilder
    private func rows(_ rows: [ComparisonRow]) -> some View {
        Section {
            ForEach(rows.filter(\.isRegular), content: row)
            ForEach(rows.filter { !$0.isRegular }, content: row)
        }
    }
    
    private var emptyState: some View {
        EmptyStateView(image: Image.system.compare, title: vm.emptyTitle, message: vm.emptyMessage)
            .listRowBackground(Color.zazuna.clear)
    }
    
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            MonthMenu(
                title: vm.monthTitle,
                months: vm.months,
                selection: $vm.month,
                label: vm.title(of:)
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
            RowValue(money: row.amount, subtitle: row.change, subtitleFont: .subheadline.monospaced())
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
