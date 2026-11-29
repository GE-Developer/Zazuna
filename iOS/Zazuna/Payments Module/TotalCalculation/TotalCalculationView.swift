//
//  TotalCalculationView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct TotalCalculationView: View {
    @State private var vm: TotalCalculationViewModel
    
    init(scope: TotalScope) {
        _vm = State(initialValue: TotalCalculationViewModel(scope: scope))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Builder
extension TotalCalculationView {
    private var content: some View {
        List {
            period
            modes
        }
        .compactTopMargin()
        .listScreenStyle()
    }
    
    private var period: some View {
        Section {
            SegmentedPicker(title: vm.title, values: CostPeriod.allCases, selection: $vm.period, label: \.title)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.zazuna.clear)
        }
    }
    
    private var modes: some View {
        Section {
            ForEach(vm.modes) { mode in
                SelectionRow(
                    title: mode.title,
                    subtitle: vm.message(for: mode),
                    subtitleLines: 2,
                    isSelected: vm.isSelected(mode)
                ) {
                    vm.select(mode)
                } icon: {}
            }
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}
