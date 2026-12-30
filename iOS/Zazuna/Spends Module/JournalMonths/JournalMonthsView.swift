//
//  JournalMonthsView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct JournalMonthsView: View {
    let vm: SpendJournalViewModel
    
    var body: some View {
        content
            .navigationTitle(vm.titles.month)
            .navigationBarTitleDisplayMode(.inline)
            .paywall(Bindable(vm).paywall)
    }
}

// MARK: - Builder
extension JournalMonthsView {
    private var content: some View {
        List {
            months
            
            if vm.canCompare {
                compare
            }
        }
        .compactTopMargin()
        .listScreenStyle()
    }
    
    private var months: some View {
        Section {
            ForEach(vm.months, id: \.self) { month in
                SelectionRow(title: vm.title(of: month), isSelected: vm.isSelected(month)) {
                    vm.select(month)
                } icon: {}
            }
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var compare: some View {
        Section {
            Button(action: { vm.compare() }) {
                IconLabel(title: vm.compareTitle, image: compareImage)
                    .foregroundStyle(Color.zazuna.mainText)
            }
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}

// MARK: - Logic
extension JournalMonthsView {
    private var compareImage: Image {
        vm.isPremium ? Image.system.compare : Image.system.lock
    }
}
