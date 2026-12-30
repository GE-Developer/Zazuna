//
//  ChatsView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ChatsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var vm: ChatsViewModel
    
    init(openChatID: UUID?) {
        _vm = State(initialValue: ChatsViewModel(openChatID: openChatID))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .confirmAlert(
                vm.deleteQuestion,
                isPresented: $vm.isShowingDelete,
                actionTitle: vm.titles.delete,
                cancelTitle: vm.titles.cancel,
                message: vm.deleteMessage
            ) {
                vm.delete()
            }
            .changeErrorAlert(vm.changes)
            .chatDetails($vm.openedChat)
            .onDayChange { vm.refreshToday() }
            .task(id: vm.loadKey) { await vm.load() }
    }
}

// MARK: - Builder
extension ChatsView {
    private var content: some View {
        List {
            if vm.isEmpty {
                EmptyStateView(image: Image.system.chats, title: vm.emptyTitle, message: vm.emptyMessage)
            } else {
                Section {
                    ForEach(vm.rows) { row($0) }
                }
            }
        }
        .listScreenStyle()
    }
    
    private func row(_ item: ChatRowItem) -> some View {
        ActionRow(deleteTitle: vm.titles.delete, open: { select(item) }, delete: { vm.requestDelete(item) }) {
            ChatRow(item: item)
        } menu: {}
        .listRowBackground(RowBackground(position: RowPosition(of: item, in: vm.rows), color: background(of: item)))
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            IconButton(title: vm.newChatTitle, image: Image.system.newChat, action: { vm.openNewChat() })
        }
    }
}

// MARK: - Logic
extension ChatsView {
    private func background(of item: ChatRowItem) -> Color {
        item.isSelected ? Color.zazuna.selection(.tone(.hamster), isDark: colorScheme == .dark) : Color.zazuna.groupBackground
    }
    
    private func select(_ item: ChatRowItem) {
        if item.isSelected {
            dismiss()
        } else {
            vm.open(item)
        }
    }
}
