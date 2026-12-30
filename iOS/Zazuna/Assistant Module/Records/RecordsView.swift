//
//  RecordsView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct RecordsView: View {
    @State private var vm: RecordsViewModel
    
    init(route: RecordsRoute) {
        _vm = State(initialValue: RecordsViewModel(route: route))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .spendDetails(vm.spends)
            .paymentDetails(vm.payments)
            .onDayChange { vm.refreshToday() }
            .task(id: vm.loadKey) { await vm.load() }
    }
}

// MARK: - Builder
extension RecordsView {
    private var content: some View {
        List {
            if vm.isEmpty {
                EmptyStateView(title: vm.emptyTitle)
            } else if let total = vm.total {
                CardTotalView(title: vm.period, amount: total, notes: vm.notes)
                    .clearRow(side: Metrics.cardInset)
                
                Section {
                    ForEach(vm.refs.indices, id: \.self) { row(at: $0) }
                }
            }
        }
        .compactTopMargin()
        .listScreenStyle()
    }
    
    private func row(at index: Int) -> some View {
        CardRowView(item: vm.row(at: index), fillsRow: true, open: { vm.open($0) })
            .listRowInsets(EdgeInsets())
            .listRowBackground(RowBackground(position: RowPosition(index: index, count: vm.refs.count)))
    }
}
