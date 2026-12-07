//
//  CategoriesView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CategoriesView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var vm: CategoriesViewModel
    
    init(kind: CategoryKind, onCreate: @escaping (UUID) -> Void) {
        _vm = State(initialValue: CategoriesViewModel(kind: kind, onCreate: onCreate))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .alert(vm.editorTitle, isPresented: $vm.isShowingEditor) {
                editor
            } message: {
                Text(vm.editorMessage)
            }
            .deleteAlert(vm.deletion, message: vm.deleteMessage, action: vm.delete)
            .changeErrorAlert(vm.changes)
            .onChange(of: vm.didCreate) { dismiss() }
    }
}

// MARK: - Builder
extension CategoriesView {
    private var content: some View {
        List {
            if vm.categories.isEmpty {
                emptyState
            } else {
                categories
            }
        }
        .listScreenStyle()
    }
    
    private var categories: some View {
        Section {
            ForEach(vm.categories, content: row)
                .onMove(perform: vm.move)
        } header: {
            SectionTitle(title: vm.kindTitle, isSecondary: true)
        }
    }
    
    private var emptyState: some View {
        EmptyStateView(
            image: Image.system.category,
            title: vm.emptyTitle,
            message: vm.emptyMessage
        )
        .listRowBackground(Color.zazuna.clear)
    }
    
    @ViewBuilder
    private var editor: some View {
        TextField(vm.namePlaceholder, text: $vm.name)
        Button(vm.cancelTitle, role: .cancel) {}
        Button(vm.saveTitle, action: save)
            .disabled(!vm.canSave)
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            CloseButton(title: vm.closeTitle)
        }
        
        ToolbarItem(placement: .primaryAction) {
            AddButton(title: vm.addTitle, action: vm.add)
        }
    }
    
    private func row(_ category: PaymentCategory) -> some View {
        Button(action: { vm.rename(category) }) {
            Text(category.title)
                .foregroundStyle(Color.zazuna.mainText)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .rowHeight(.line)
        }
        .swipeActions {
            deleteButton(for: category)
                .tint(Color.zazuna.destructive)
        }
        .contextMenu { menu(for: category) }
        .listRowBackground(RowBackground(position: RowPosition(of: category, in: vm.categories)))
    }
    
    @ViewBuilder
    private func menu(for category: PaymentCategory) -> some View {
        Button(action: { vm.rename(category) }) {
            IconLabel(title: vm.renameTitle, image: Image.system.edit)
        }
        
        deleteButton(for: category, role: .destructive)
    }
    
    private func deleteButton(for category: PaymentCategory, role: ButtonRole? = nil) -> some View {
        Button(role: role, action: { vm.requestDelete(category) }) {
            IconLabel(title: vm.deletion.title, image: Image.system.trash)
        }
    }
}

// MARK: - Logic
extension CategoriesView {
    private func save() {
        withAnimation(.zazuna(reduceMotion: reduceMotion)) { vm.save() }
    }
}
