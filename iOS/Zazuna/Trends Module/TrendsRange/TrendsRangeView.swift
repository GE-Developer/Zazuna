//
//  TrendsRangeView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct TrendsRangeView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var vm: TrendsRangeViewModel
    
    private let apply: (MonthSpan) -> Void
    
    init(span: MonthSpan, current: Int, historyFirst: Int?, isPremium: Bool, apply: @escaping (MonthSpan) -> Void) {
        _vm = State(initialValue: TrendsRangeViewModel(span: span, current: current, historyFirst: historyFirst, isPremium: isPremium))
        self.apply = apply
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { FormToolbar(titles: vm.titles, canSave: true, close: { dismiss() }, save: { save() }) }
            .paywall($vm.paywall)
    }
}

// MARK: - Builder
extension TrendsRangeView {
    private var content: some View {
        Form {
            ChipsSection(title: vm.presetsTitle) {
                ChoiceChips(
                    items: vm.presets,
                    title: { vm.title(of: $0) },
                    image: { presetImage($0) },
                    isSelected: { vm.isSelected($0) },
                    select: { vm.select($0) }
                ) {}
            }
            
            monthSection(vm.fromTitle, selection: $vm.first)
            monthSection(vm.toTitle, selection: $vm.last, hint: vm.premiumHint)
        }
        .compactTopMargin()
        .listScreenStyle()
    }
    
    private func monthSection(_ title: String, selection: Binding<Int>, hint: String? = nil) -> some View {
        Section {
            Picker(title, selection: selection) {
                ForEach(vm.months, id: \.self) { month in
                    monthRow(month)
                        .tag(month)
                }
            }
            .pickerStyle(.wheel)
        } header: {
            SectionTitle(title: title, isSecondary: true)
        } footer: {
            FormHint(text: hint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private func monthRow(_ month: Int) -> some View {
        HStack(spacing: 6) {
            if vm.isLocked(month: month) {
                Image.system.lock
                    .foregroundStyle(Color.zazuna.secondaryText)
            }
            
            Text(vm.title(of: month))
        }
    }
}

// MARK: - Logic
extension TrendsRangeView {
    private func presetImage(_ preset: TrendsPreset) -> Image? {
        vm.isLocked(preset) ? Image.system.lock : nil
    }
    
    private func save() {
        apply(vm.span)
        dismiss()
    }
}
