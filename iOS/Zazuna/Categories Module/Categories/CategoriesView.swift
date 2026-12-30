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
            .actionAlerts(vm)
            .task(id: vm.moveSettler.moves) { await vm.moveSettler.settle() }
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
            ForEach(vm.categories) { row($0) }
                .onMove { vm.move(from: $0, to: $1) }
        } header: {
            SectionTitle(title: vm.kindTitle, isSecondary: true)
        }
        .id(vm.moveSettler.revision)
    }
    
    private var emptyState: some View {
        EmptyStateView(
            image: Image.system.category,
            title: vm.emptyTitle,
            message: vm.emptyMessage
        )
    }
    
    @ViewBuilder
    private var editor: some View {
        TextField(vm.titles.name, text: $vm.name)
        Button(vm.titles.cancel, role: .cancel) {}
        Button(vm.saveTitle, action: { save() })
            .disabled(!vm.canSave)
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            CloseButton(title: vm.titles.close)
        }
        
        ToolbarItem(placement: .primaryAction) {
            AddButton(title: vm.addTitle, action: { vm.add() })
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
            DeleteButton(title: vm.deletion.title, action: { vm.requestDelete(category) })
                .tint(Color.zazuna.destructive)
        }
        .contextMenu {
            IconButton(title: vm.renameTitle, image: Image.system.edit, action: { vm.rename(category) })
            DeleteButton(title: vm.deletion.title, role: .destructive, action: { vm.requestDelete(category) })
        }
        .listRowBackground(RowBackground(position: RowPosition(of: category, in: vm.categories)))
    }
}

// MARK: - Logic
extension CategoriesView {
    private func save() {
        withAnimation(.zazuna(reduceMotion: reduceMotion)) { vm.save() }
    }
}
