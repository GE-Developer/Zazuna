//
//  CurrencyPickerView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CurrencyPickerView: View {
    @Environment(\.dismiss) private var dismiss
    
    @Binding var selection: String?
    
    var follow: CurrencyFollow?
    
    @State private var vm = CurrencyPickerViewModel()
    
    init(selection: Binding<String?>, follow: CurrencyFollow? = nil) {
        _selection = selection
        self.follow = follow
    }
    
    init(selection: Binding<String>) {
        self.init(selection: Binding { selection.wrappedValue } set: { $0.map { selection.wrappedValue = $0 } })
    }
    
    var body: some View {
        content
            .navigationTitle(follow?.screenTitle ?? vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .pinnedSearch(text: $vm.searchText, isPresented: $vm.isSearching, prompt: vm.searchPrompt)
    }
}

// MARK: - Builder
extension CurrencyPickerView {
    private var content: some View {
        List {
            if let follow, vm.searchText.isEmpty {
                followSection(follow)
            }
            
            currencies
        }
        .compactTopMargin()
        .scrollDismissesKeyboard(.immediately)
        .emptyState(vm.currencies.isEmpty) { emptyState }
        .listScreenStyle()
    }
    
    private var emptyState: some View {
        EmptyStateView(
            image: Image.system.search,
            title: vm.emptyTitle,
            message: vm.emptyMessage
        )
    }
    
    private var currencies: some View {
        Section {
            ForEach(vm.currencies) { currency in
                SelectionRow(
                    title: vm.title(for: currency),
                    subtitle: vm.subtitle(for: currency),
                    isSelected: currency.code == selection
                ) {
                    select(currency)
                } icon: {
                    flag(of: currency)
                }
            }
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private func followSection(_ follow: CurrencyFollow) -> some View {
        Section {
            SelectionRow(title: follow.title, subtitle: follow.subtitle, isSelected: selection.map { code in !vm.currencies.contains { $0.code == code } } ?? true) {
                select(nil)
            } icon: {
                Image.system.currency
                    .imageScale(.large)
                    .foregroundStyle(Color.zazuna.accent)
                    .accessibilityHidden(true)
            }
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private func flag(of currency: Currency) -> some View {
        if let flag = currency.flag {
            Text(flag)
                .font(.title2)
        } else {
            Image.system.noFlag
                .imageScale(.large)
                .foregroundStyle(Color.zazuna.secondaryText)
        }
    }
}

// MARK: - Logic
extension CurrencyPickerView {
    private func select(_ currency: Currency?) {
        selection = currency?.code
        vm.didSelect()
        $vm.isSearching.endSearch { dismiss() }
    }
}
