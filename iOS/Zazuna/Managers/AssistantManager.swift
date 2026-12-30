//
//  AssistantManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AssistantManager {
    var visibleChatID: UUID?
    var texts: [UUID: String] = [:]
    
    private(set) var turn: AssistantTurn?
    private(set) var lastArrival: AssistantArrival?
    
    private var canAsk: Bool {
        guard case .ready = ai.assistantAvailability else { return false }
        return network.isConnected
    }
    
    private var reruns: [UUID: UUID] = [:]
    
    static let newChatKey = UUID.stable("assistant/new-chat")
    
    let source: AssistantSnapshotSource
    
    private let store = AssistantStore.shared
    private let ai = AIManager.shared
    private let network = NetworkMonitor.shared
    
    init(source: AssistantSnapshotSource) {
        self.source = source
    }
    
    func isAnswering(in chatID: UUID?) -> Bool {
        guard let turn, turn.isLive else { return false }
        return turn.chatID == chatID
    }
    
    func send(_ text: String, to chatID: UUID?) async -> UUID? {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, turn?.isLive != true, canAsk, hasRoom(in: chatID) else { return nil }
        
        let now = AppDependencies.now
        let chat = chatID ?? UUID()
        let questionID = UUID()
        do {
            try ask(question, id: questionID, in: chat, isNew: chatID == nil, now: now)
            markUnanswered(in: chat)
            
            let turn = makeTurn(questionID: questionID, chatID: chat, record: nil)
            self.turn = turn
            turn.start()
            return chat
        } catch {
            Log.assistant.failure("Question not saved", error)
            await discard(chat, isNew: chatID == nil)
            return nil
        }
    }
    
    func runLocal(_ op: AssistantOp, label: String, to chatID: UUID?) async -> UUID? {
        guard !isAnswering(in: chatID), hasRoom(in: chatID) else { return nil }
        
        let now = AppDependencies.now
        let generation = store.stack.storeGeneration
        let built = await Log.assistant.attempt("Cards not built") { try await localCards(for: op, now: now) }
        guard let cards = built, store.stack.storeGeneration == generation, !isAnswering(in: chatID) else { return nil }
        
        let chat = chatID ?? UUID()
        do {
            try ask(label, id: UUID(), in: chat, isNew: chatID == nil, now: now)
            let ids = cards.map { _ in UUID() }
            for (id, card) in zip(ids, cards) {
                try store.append(card, id: id, to: chat, now: now)
            }
            if let first = ids.first {
                lastArrival = AssistantArrival(id: UUID(), chatID: chat, messageID: first)
            }
            return chat
        } catch {
            Log.assistant.failure("Cards not saved", error)
            await discard(chat, isNew: chatID == nil)
            return nil
        }
    }
    
    func rerun(cardID: UUID, in chatID: UUID, with op: AssistantOp) async {
        guard !isAnswering(in: chatID) else { return }
        
        let run = UUID()
        reruns[cardID] = run
        let now = AppDependencies.now
        guard
            let messages = await Log.assistant.attempt("Messages not read", { try await store.loadMessages(of: chatID) }),
            let edition = messages.first(where: { $0.id == cardID }).flatMap({ $0.payload.edition }),
            let card = await Log.assistant.attempt("Cards not built", { try await localCards(for: op, now: now) })?.first,
            let edited = withEdition(edition + 1, of: card),
            reruns[cardID] == run,
            !isAnswering(in: chatID)
        else { return }
        
        let words = messages.filter { message in
            guard case .answer(let answer) = message.payload else { return false }
            return answer.describes.contains(cardID)
        }
        Log.assistant.attempt("Card not replaced") {
            try store.replace(edited, of: cardID)
            try store.delete(messageIDs: words.map(\.id))
        }
    }
    
    func records(of query: SearchQuery, now: Date) async throws -> SearchRecordList {
        let calendar = Calendar.zazuna
        let start = SearchEngine(calendar: calendar, today: now).window(of: query).start
        let snapshot = try await source.make(journals: .since(calendar.dayString(from: start)), chatDrafts: [], now: now)
        return await OffMain.run { SearchTool().records(of: query, snapshot: snapshot) }
    }
    
    func retry(questionID: UUID) {
        guard turn?.isLive != true else { return }
        
        if let turn, turn.questionID == questionID {
            turn.retry()
        } else if let record = store.turn(id: questionID) {
            let rebuilt = makeTurn(questionID: record.id, chatID: record.chatID, record: record)
            turn = rebuilt
            rebuilt.retry()
        }
    }
    
    func stop() {
        turn?.stop()
    }
    
    func cancelAll() {
        turn?.cancel()
        turn = nil
    }
    
    func deleteChat(_ chatID: UUID) async throws {
        if turn?.chatID == chatID {
            cancelAll()
        }
        texts[chatID] = nil
        try await store.deleteChat(chatID)
    }
    
    func markSeen(_ chatID: UUID) {
        for record in store.turns(of: chatID) {
            if record.phase == .done {
                Log.assistant.attempt("Turn not deleted") { try store.deleteTurn(id: record.id) }
            } else if record.isUnseen {
                var seen = record
                seen.isUnseen = false
                Log.assistant.attempt("Turn not saved") { try store.saveTurn(seen) }
            }
        }
    }
    
    private func makeTurn(questionID: UUID, chatID: UUID, record: AssistantTurnRecord?) -> AssistantTurn {
        AssistantTurn(
            questionID: questionID,
            chatID: chatID,
            record: record,
            source: source,
            isVisible: { [weak self] in
                self?.visibleChatID == chatID
            },
            arrived: { [weak self] messageID in
                self?.lastArrival = AssistantArrival(id: UUID(), chatID: chatID, messageID: messageID)
            }
        )
    }
    
    private func ask(_ text: String, id: UUID, in chatID: UUID, isNew: Bool, now: Date) throws {
        if isNew {
            try store.createChat(chatID, title: ChatTitle.make(from: text), now: now)
        }
        try store.append(.question(AssistantQuestion(text: text)), id: id, to: chatID, now: now)
    }
    
    private func discard(_ chatID: UUID, isNew: Bool) async {
        guard isNew else { return }
        await Log.assistant.attempt("Empty chat not deleted") { try await store.deleteChat(chatID) }
    }
    
    private func hasRoom(in chatID: UUID?) -> Bool {
        guard let chatID else { return true }
        return store.messageCount(of: chatID) <= AssistantStore.messageLimit - AssistantStore.turnRoom
    }
    
    private func markUnanswered(in chatID: UUID) {
        for record in store.turns(of: chatID) {
            let next = AssistantFlow.next(record.phase, on: .newerQuestion)
            guard next != record.phase else { continue }
            
            var unanswered = record
            unanswered.phase = next
            Log.assistant.attempt("Turn not saved") { try store.saveTurn(unanswered) }
        }
    }
    
    private func localCards(for op: AssistantOp, now: Date) async throws -> [AssistantPayload] {
        let lists = try await source.make(journals: .none, chatDrafts: [], now: now)
        let maps = await OffMain.run { AssistantContext.build(lists).maps }
        let need = AssistantJournalWindow.need(for: [op], maps: maps, today: now, calendar: lists.calendar)
        let snapshot = need == .none ? lists : try await source.make(journals: need, chatDrafts: [], now: now)
        return await OffMain.run { AssistantTools.run([op], maps: maps, snapshot: snapshot).flatMap { $0.cards } }
    }
    
    private func withEdition(_ edition: Int, of payload: AssistantPayload) -> AssistantPayload? {
        switch payload {
        case .search(var card):
            card.edition = edition
            return .search(card)
        case .review(var card):
            card.edition = edition
            return .review(card)
        case .show(var card):
            card.edition = edition
            return .show(card)
        default:
            return nil
        }
    }
}
