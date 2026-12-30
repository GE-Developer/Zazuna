//
//  CatalogView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CatalogView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var vm: CatalogViewModel
    
    init(kind: PaymentKind) {
        _vm = State(initialValue: CatalogViewModel(kind: kind))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .pinnedSearch(vm.search, prompt: vm.titles.search)
            .searchPresentationToolbarBehavior(.avoidHidingContent)
            .toolbar { toolbar }
            .navigationDestination(item: $vm.newPayment) { payment in
                NavigationLazyView(
                    PaymentFormView(payment: payment, isNew: true) { dismiss() }
                )
            }
    }
}

// MARK: - Builder
extension CatalogView {
    private var content: some View {
        List(vm.sections) { section($0) }
            .compactTopMargin()
            .scrollDismissesKeyboard(.immediately)
            .emptyState(vm.sections.isEmpty) { emptyState }
            .listScreenStyle(glow: Color.zazuna.glow)
    }
    
    private var emptyState: some View {
        EmptyStateView(
            image: Image.system.search,
            title: vm.titles.noResults,
            message: vm.emptyMessage
        )
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            CloseButton(title: vm.titles.close)
        }
        
        ToolbarItem(placement: .topBarTrailing) {
            AddButton(title: vm.customTitle, action: { open(vm.customPayment()) })
                .tint(Color.zazuna.accent)
        }
    }
    
    private func section(_ section: CatalogSection) -> some View {
        Section {
            ForEach(section.services) { row(for: $0) }
        } header: {
            SectionTitle(title: section.title)
        }
    }
    
    private func row(for service: ServicePreset) -> some View {
        Button(action: { open(vm.payment(for: service)) }) {
            ServiceRow(service: service)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}

// MARK: - Logic
extension CatalogView {
    private func open(_ payment: Payment) {
        vm.search.end { vm.newPayment = payment }
    }
}
