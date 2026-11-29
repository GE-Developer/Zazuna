//
//  LanguageView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct LanguageView: View {
    @State private var vm = LanguageViewModel()
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .pinnedSearch(text: $vm.searchText, isPresented: $vm.isSearching, prompt: vm.searchPrompt)
    }
}

// MARK: - Builder
extension LanguageView {
    private var content: some View {
        List {
            section(vm.pinned)
            section(vm.others)
        }
        .compactTopMargin()
        .scrollDismissesKeyboard(.immediately)
        .emptyState(vm.isEmpty) { emptyState }
        .listScreenStyle()
    }
    
    private var emptyState: some View {
        EmptyStateView(
            image: Image.system.search,
            title: vm.emptyTitle,
            message: vm.emptyMessage
        )
    }
    
    private func section(_ languages: [Language]) -> some View {
        Section {
            ForEach(languages) { language in
                SelectionRow(
                    title: language.name,
                    subtitle: language.localizedName,
                    isSelected: vm.isSelected(language)
                ) {
                    vm.select(language)
                } icon: {}
            }
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}
