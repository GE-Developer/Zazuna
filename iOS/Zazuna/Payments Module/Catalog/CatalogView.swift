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
        NavigationStack {
            content
                .navigationTitle(vm.title)
                .navigationBarTitleDisplayMode(.inline)
                .pinnedSearch(text: $vm.searchText, isPresented: $vm.isSearching, prompt: vm.searchPrompt)
                .toolbar { toolbar }
                .navigationDestination(item: $vm.newPayment) { payment in
                    NavigationLazyView(
                        PaymentFormView(payment: payment, isNew: true) { dismiss() }
                    )
                }
        }
        .barStyle()
    }
}

// MARK: - Builder
extension CatalogView {
    private var content: some View {
        List(vm.sections, rowContent: section)
            .compactTopMargin()
            .scrollDismissesKeyboard(.immediately)
            .emptyState(vm.sections.isEmpty) { emptyState }
            .listScreenStyle(glow: Color.zazuna.glow)
            .safeAreaInset(edge: .bottom) { customButton }
    }
    
    private var emptyState: some View {
        EmptyStateView(
            image: Image.system.search,
            title: vm.emptyTitle,
            message: vm.emptyMessage
        )
    }
    
    private var customButton: some View {
        Button(action: { open(vm.customPayment()) }) {
            Text(vm.customTitle)
                .fontWeight(.medium)
                .frame(maxWidth: .infinity, minHeight: Metrics.hitTarget)
        }
        .prominentButtonStyle()
        .buttonBorderShape(.capsule)
        .tint(Color.zazuna.accent)
        .padding(.horizontal)
        .padding(.vertical, Metrics.barInset)
        .background(.bar)
    }
    
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            CloseButton(title: vm.closeTitle)
        }
    }
    
    private func section(_ section: CatalogSection) -> some View {
        Section {
            ForEach(section.services, content: row)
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
        $vm.isSearching.endSearch { vm.newPayment = payment }
    }
}
