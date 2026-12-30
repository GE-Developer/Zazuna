//
//  ChatsViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class ChatsViewModel {
    var isShowingDelete = false
    var openedChat: ChatRoute?
    
    var loadKey: [AnyHashable] {
        [store.revision, Calendar.zazuna.dayString(from: today), languages.currentLanguageID]
    }
    
    var deleteMessage: String {
        String(format: L10n("Assistant.delete.message"), pending?.title ?? "")
    }
    
    var isEmpty: Bool {
        isLoaded && rows.isEmpty
    }
    
    private(set) var rows: [ChatRowItem] = []
    private(set) var today = AppDependencies.now
    
    private var pending: ChatRowItem?
    private var loadedKey: [AnyHashable]?
    private var isLoaded = false
    
    let title = L10n("Assistant.chats")
    let newChatTitle = L10n("Assistant.newChat")
    let deleteQuestion = L10n("Assistant.delete.question")
    let emptyTitle = L10n("Assistant.noChats")
    let emptyMessage = L10n("Assistant.noChats.message")
    let titles = CommonTitles()
    let changes = ChangeRunner()
    
    private let openChatID: UUID?
    private let store = AssistantStore.shared
    private let manager = AssistantManager.shared
    private let languages = LanguageManager.shared
    private let haptics = HapticsManager.shared
    
    init(openChatID: UUID?) {
        self.openChatID = openChatID
    }
    
    func load() async {
        guard loadKey != loadedKey else { return }
        guard let loaded = await KeyedLoad.value(key: { loadKey }, load: { try await store.loadChats() }) else { return }
        
        rows = loaded.value.map { ChatRowItem(chat: $0, isSelected: $0.id == openChatID, today: today, locale: languages.locale) }
        loadedKey = loaded.key
        isLoaded = true
    }
    
    func refreshToday() {
        today = AppDependencies.now
    }
    
    func open(_ row: ChatRowItem) {
        openedChat = ChatRoute(chatID: row.id)
    }
    
    func openNewChat() {
        openedChat = ChatRoute(chatID: nil)
    }
    
    func requestDelete(_ row: ChatRowItem) {
        pending = row
        haptics.play(.warning)
        isShowingDelete = true
    }
    
    func delete() {
        guard let pending else { return }
        Task { await changes.run(.light) { try await manager.deleteChat(pending.id) } }
    }
}
