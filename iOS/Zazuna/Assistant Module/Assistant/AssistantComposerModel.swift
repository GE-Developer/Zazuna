//
//  AssistantComposerModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AssistantComposerModel {
    @ObservationIgnored private var isReturnPressed = false
    
    var chatID: UUID?
    
    var text: String {
        get { manager.texts[key] ?? "" }
        set { manager.texts[key] = newValue }
    }
    
    var key: UUID {
        chatID ?? AssistantManager.newChatKey
    }
    
    var hint: ComposerHint {
        hint(for: text)
    }
    
    var canPost: Bool {
        hint(for: sampleQuestion).canSend
    }
    
    var isFull: Bool {
        hint(for: "").isFull
    }
    
    var isAnswering: Bool {
        manager.isAnswering(in: chatID)
    }
    
    var status: AIStatusText {
        AIStatusText(locale: languages.locale, task: .chat)
    }
    
    private(set) var insertCount = 0
    
    private let manager: AssistantManager
    private let store = AssistantStore.shared
    private let ai = AIManager.shared
    private let purchases = PurchaseManager.shared
    private let network = NetworkMonitor.shared
    private let languages = LanguageManager.shared
    private let haptics = HapticsManager.shared
    private let sampleQuestion = "?"
    
    init(chatID: UUID?, manager: AssistantManager) {
        self.chatID = chatID
        self.manager = manager
    }
    
    func hint(for draft: String) -> ComposerHint {
        ComposerHint(
            draft: draft,
            availability: ai.assistantAvailability,
            isOnline: network.isConnected,
            isAnswering: isAnswering,
            isAnsweringElsewhere: manager.turn?.isLive == true && !isAnswering,
            messageCount: chatID.map { store.messageCount(of: $0) } ?? 0,
            canPurchase: purchases.canPurchase,
            status: status,
            now: AppDependencies.now
        )
    }
    
    func insert(_ example: String) {
        haptics.play(.selection)
        text = example
        insertCount += 1
    }
    
    func take() -> String? {
        guard hint.canSend else { return nil }
        
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        text = ""
        return question
    }
    
    func restore(_ question: String, at key: UUID) {
        guard manager.texts[key, default: ""].isEmpty else { return }
        manager.texts[key] = question
    }
    
    func returnPressed(withShift isShifted: Bool) {
        isReturnPressed = !isShifted
    }
    
    func endsQuestion(from old: String, to new: String) -> Bool {
        guard isReturnPressed, lineBreakCount(in: new) == lineBreakCount(in: old) + 1 else { return false }
        isReturnPressed = false
        
        let isBreakOnly = new.count <= old.count + 1
        guard isBreakOnly || new.last?.isNewline == true else { return false }
        
        text = isBreakOnly ? old : String(new.dropLast())
        return true
    }
    
    private func lineBreakCount(in text: String) -> Int {
        text.filter { $0.isNewline }.count
    }
}
