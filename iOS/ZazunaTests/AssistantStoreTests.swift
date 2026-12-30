//
//  AssistantStoreTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct AssistantStoreTests {
    private let morning = Fixture.moment("2026-12-16", 9)
    
    private func question(_ text: String) -> AssistantPayload {
        .question(AssistantQuestion(text: text))
    }
    
    private func turn(_ chatID: UUID, isUnseen: Bool = false, phase: AssistantTurnPhase = .planning, at date: Date? = nil) -> AssistantTurnRecord {
        let date = date ?? morning
        let state = AssistantTurnState(planCallID: UUID().uuidString.lowercased(), planBody: Data("{\"v\":1}".utf8), startedAt: date, maps: ContextMaps(payments: [1: UUID()]))
        return AssistantTurnRecord(id: UUID(), chatID: chatID, phase: phase, state: state, isUnseen: isUnseen, createdAt: date)
    }
    
    private func counts(in stack: CoreDataStack) throws -> [Int] {
        [
            try stack.count(of: AssistantChatEntity.self),
            try stack.count(of: AssistantMessageEntity.self),
            try stack.count(of: AssistantTurnEntity.self)
        ]
    }
    
    private func endsAtAWord(_ title: String, in text: String) -> Bool {
        var ends: [Int] = []
        text.enumerateSubstrings(in: text.startIndex..<text.endIndex, options: [.byWords, .substringNotRequired]) { _, range, _, _ in
            ends.append(text.distance(from: text.startIndex, to: range.upperBound))
        }
        return ends.contains(title.count)
    }
    
    @Test func appendedMessagesComeBackInTheirOrder() async throws {
        let usage = try Usage()
        let store = usage.chats
        
        #expect(!store.hasChats())
        
        let chat = try seededChat(in: store, messages: 3)
        let loaded = try await store.loadMessages(of: chat.id)
        
        #expect(loaded == chat.messages)
        #expect(loaded.map(\.order) == [0, 1, 2])
        #expect(loaded.first?.payload == question("Вопрос 0"))
        #expect(store.hasChats())
        #expect(store.messageCount(of: chat.id) == 3)
        #expect(store.chatExists(chat.id))
        #expect(!store.chatExists(UUID()))
    }
    
    @Test func equalOrdersSortByTimeAndThenByID() async throws {
        let usage = try Usage()
        let store = usage.chats
        let chat = try seededChat(in: store, messages: 1)
        let chatEntity = try #require(try usage.stack.first(AssistantChatEntity.self, id: chat.id))
        let ids = [UUID(), UUID()].sorted { $0.uuidString < $1.uuidString }
        let later = AssistantMessage(id: UUID(), chatID: chat.id, order: 1, createdAt: morning.addingTimeInterval(60), payload: .notice)
        let earlier = [ids[1], ids[0]].map { AssistantMessage(id: $0, chatID: chat.id, order: 1, createdAt: morning.addingTimeInterval(30), payload: .notice) }
        
        for message in [later] + earlier {
            AssistantMessageEntity(context: usage.stack.context).update(from: message, payload: try message.payload.jsonString(), chat: chatEntity)
        }
        try usage.stack.save()
        
        let loaded = try await store.loadMessages(of: chat.id)
        
        #expect(loaded.map(\.id) == [chat.messages[0].id, ids[0], ids[1], later.id])
    }
    
    @Test func deletingAChatRemovesItsMessagesInChunksThenTheChatAndItsTurns() async throws {
        let usage = try Usage()
        let store = usage.chats
        let deleted = try seededChat(in: store, messages: 150)
        let kept = try seededChat(in: store, messages: 2)
        try store.saveTurn(turn(deleted.id))
        try store.saveTurn(turn(kept.id))
        var messagesAfterSaves: [Int] = []
        usage.stack.onLocalChange {
            messagesAfterSaves.append((try? usage.stack.count(of: AssistantMessageEntity.self)) ?? -1)
        }
        
        try await store.deleteChat(deleted.id)
        
        #expect(messagesAfterSaves == [52, 2, 2])
        #expect(!store.chatExists(deleted.id))
        #expect(store.chatExists(kept.id))
        #expect(store.turns(of: deleted.id).isEmpty)
        #expect(store.turns(of: kept.id).count == 1)
        #expect(store.messageCount(of: kept.id) == 2)
        #expect(!usage.stack.context.hasChanges)
    }
    
    @Test func appendRefusesAFullChatAHugePayloadAndAMissingChat() throws {
        let usage = try Usage()
        let store = usage.chats
        let full = try seededChat(in: store, messages: AssistantStore.messageLimit)
        let other = try seededChat(in: store)
        let huge = question(String(repeating: "к", count: AssistantStore.payloadLimit))
        
        #expect(throws: AssistantStoreError.full) {
            try store.append(.notice, id: UUID(), to: full.id, now: morning)
        }
        #expect(throws: AssistantStoreError.tooLarge) {
            try store.append(huge, id: UUID(), to: other.id, now: morning)
        }
        #expect(throws: AssistantStoreError.missingChat) {
            try store.append(.notice, id: UUID(), to: UUID(), now: morning)
        }
        #expect(throws: AssistantStoreError.tooLarge) {
            try store.replace(huge, of: full.messages[0].id)
        }
        #expect(store.messageCount(of: full.id) == AssistantStore.messageLimit)
        #expect(store.messageCount(of: other.id) == 0)
        #expect(!usage.stack.context.hasChanges)
    }
    
    @Test func chatKindsReachTheOutboxAndTurnRowsDoNot() throws {
        let usage = try Usage()
        let store = usage.chats
        let chat = try seededChat(in: store, messages: 1)
        try store.saveTurn(turn(chat.id))
        
        let rows = try SyncOutbox(context: usage.stack.context).all()
        
        #expect(rows.compactMap(\.recordType).sorted() == ["chat", "chatMessage"])
        #expect(store.turns(of: chat.id).count == 1)
    }
    
    @Test func everyWriteLeavesTheContextClean() async throws {
        let usage = try Usage()
        let store = usage.chats
        let context = usage.stack.context
        let chat = try seededChat(in: store, messages: 2)
        let record = turn(chat.id)
        
        #expect(!context.hasChanges)
        
        try store.replace(.notice, of: chat.messages[0].id)
        #expect(!context.hasChanges)
        
        try store.saveTurn(record)
        #expect(!context.hasChanges)
        
        try store.delete(messageIDs: [chat.messages[1].id])
        #expect(!context.hasChanges)
        
        try store.deleteTurn(id: record.id)
        #expect(!context.hasChanges)
        
        store.chatsApplied()
        #expect(!context.hasChanges)
        
        try await store.deleteChat(chat.id)
        #expect(!context.hasChanges)
    }
    
    @Test func failingSyncPassKeepsTheTurnRows() async throws {
        let usage = try Usage()
        let store = usage.chats
        let chat = try seededChat(in: store)
        let record = turn(chat.id)
        try store.saveTurn(record)
        
        await #expect(throws: URLError.self) {
            try await SyncPass(stack: usage.stack, transport: ScriptedTransport(server: MemorySyncServer(), pullFailures: 1), settings: nil) { true }.run()
        }
        
        #expect(store.turn(id: record.id) == record)
    }
    
    @Test func eraseAndResetRemoveChatsMessagesAndTurns() throws {
        let usage = try Usage()
        let store = usage.chats
        let chat = try seededChat(in: store, messages: 2)
        try store.saveTurn(turn(chat.id))
        
        usage.stack.erase()
        
        #expect(try counts(in: usage.stack) == [0, 0, 0])
        
        let again = try seededChat(in: store, messages: 2)
        try store.saveTurn(turn(again.id))
        
        #expect(try counts(in: usage.stack) == [1, 2, 1])
        
        try usage.stack.resetData(epoch: 1)
        
        #expect(try counts(in: usage.stack) == [0, 0, 0])
    }
    
    @Test func chatsAreListedByTheirLastActivity() async throws {
        let usage = try Usage()
        let store = usage.chats
        let older = try seededChat(in: store, at: morning)
        let newer = try seededChat(in: store, at: morning.addingTimeInterval(3_600))
        let empty = try seededChat(in: store, at: morning.addingTimeInterval(1_800))
        let latest = try store.append(question("А в октябре?"), id: UUID(), to: older.id, now: morning.addingTimeInterval(7_200))
        let answered = try store.append(question("Сколько на кафе?"), id: UUID(), to: newer.id, now: morning.addingTimeInterval(3_700))
        
        let chats = try await store.loadChats()
        
        #expect(chats.map(\.id) == [older.id, newer.id, empty.id])
        #expect(chats.map(\.lastActivity) == [latest.createdAt, answered.createdAt, morning.addingTimeInterval(1_800)])
        #expect(chats.map(\.createdAt) == [morning, morning.addingTimeInterval(3_600), morning.addingTimeInterval(1_800)])
        #expect(chats.allSatisfy { $0.title == "Кафе в ноябре" && !$0.isUnseen })
    }
    
    @Test func unseenChatsAreOnlyThoseThatExist() async throws {
        let usage = try Usage()
        let store = usage.chats
        let unseen = try seededChat(in: store)
        let seen = try seededChat(in: store)
        try store.saveTurn(turn(unseen.id, isUnseen: true))
        try store.saveTurn(turn(seen.id))
        try store.saveTurn(turn(UUID(), isUnseen: true))
        
        let chats = try await store.loadChats()
        
        #expect(store.unseenChatIDs() == [unseen.id])
        #expect(chats.filter(\.isUnseen).map(\.id) == [unseen.id])
    }
    
    @Test func appliedChatsPageDeletesTheTurnRowsOfChatsThatAreGone() throws {
        let usage = try Usage()
        let store = usage.chats
        let chat = try seededChat(in: store)
        let kept = turn(chat.id, isUnseen: true)
        let orphan = turn(UUID(), isUnseen: true)
        try store.saveTurn(kept)
        try store.saveTurn(orphan)
        let revision = store.revision
        
        store.chatsApplied()
        
        #expect(store.turn(id: kept.id) == kept)
        #expect(store.turn(id: orphan.id) == nil)
        #expect(store.unseenChatIDs() == [chat.id])
        #expect(store.revision == revision + 1)
        #expect(!usage.stack.context.hasChanges)
    }
    
    @Test func appliedChatsPageNeverSavesWorkLeftPending() throws {
        let usage = try Usage()
        let store = usage.chats
        let orphan = turn(UUID())
        try store.saveTurn(orphan)
        AssistantChatEntity(context: usage.stack.context).update(id: UUID(), title: "Кафе", createdAt: morning)
        
        store.chatsApplied()
        
        #expect(store.turn(id: orphan.id) == orphan)
        #expect(usage.stack.context.hasChanges)
        
        usage.stack.context.rollback()
        store.chatsApplied()
        
        #expect(store.turn(id: orphan.id) == nil)
    }
    
    @Test func turnRowsComeBackAsSavedInTheirOrder() throws {
        let usage = try Usage()
        let store = usage.chats
        let chat = try seededChat(in: store)
        var first = turn(chat.id, at: morning)
        let second = turn(chat.id, phase: .stepFailed, at: morning.addingTimeInterval(60))
        try store.saveTurn(second)
        try store.saveTurn(first)
        
        first.phase = .searching
        first.state.failure = .noPlan
        first.state.describes = [DescribedCard(id: UUID(), edition: 2)]
        try store.saveTurn(first)
        
        #expect(store.turns(of: chat.id) == [first, second])
        #expect(store.turn(id: first.id) == first)
        
        try store.deleteTurn(id: first.id)
        
        #expect(store.turns(of: chat.id) == [second])
    }
    
    @Test func readRunsOffTheMainThread() async throws {
        let usage = try Usage()
        
        let isMainThread = try await usage.chats.stack.read { _ in Thread.isMainThread }
        
        #expect(!isMainThread)
    }
    
    @Test func keyedLoadOfATranscriptKeepsAMessageAddedDuringTheLoad() async throws {
        let usage = try Usage()
        let store = usage.chats
        let chat = try seededChat(in: store, messages: 1)
        var added: AssistantMessage?
        
        let loaded = await KeyedLoad.value(key: { [chat.id, store.revision] }, load: {
            let messages = try await store.loadMessages(of: chat.id)
            if added == nil {
                added = try store.append(.notice, id: UUID(), to: chat.id, now: morning.addingTimeInterval(60))
            }
            return messages
        })
        let message = try #require(added)
        let key: [AnyHashable] = [chat.id, store.revision]
        
        #expect(loaded?.value == chat.messages + [message])
        #expect(loaded?.key == key)
    }
    
    @Test func onlyOwnWritesAndStoreChangesMoveTheRevision() throws {
        let center = NotificationCenter()
        let stack = CoreDataStack(storeURL: try Usage.newURL(), timeZone: TimeZoneObserver(center: center))
        let store = AssistantStore(stack: stack)
        let revision = store.revision
        
        stack.notifyChanges()
        center.post(name: .NSSystemTimeZoneDidChange, object: nil)
        
        #expect(store.revision == revision)
        
        try store.createChat(UUID(), title: "Кафе", now: morning)
        
        #expect(store.revision == revision + 1)
        
        stack.erase()
        
        #expect(store.revision == revision + 2)
        
        try stack.resetData(epoch: 2)
        
        #expect(store.revision == revision + 3)
    }
    
    @Test func chatTitleIsTheFirstLineWithSingleSpaces() {
        #expect(ChatTitle.make(from: "  Сколько   я\tпотратил\n на кафе?") == "Сколько я потратил")
        #expect(ChatTitle.make(from: "\n\nКафе в ноябре\nи в октябре") == "Кафе в ноябре")
        #expect(ChatTitle.make(from: " \n ") == "")
    }
    
    @Test func longChatTitleEndsAtAWordWithinSixtyCharacters() {
        let exact = "Сколько я потратил на кафе и рестораны в ноябре по сравнению с октябрём"
        let inside = "Покажи все мои подписки и обязательные платежи за прошлый квартал пожалуйста"
        let word = String(repeating: "a", count: 80)
        
        #expect(ChatTitle.make(from: exact) == "Сколько я потратил на кафе и рестораны в ноябре по сравнению")
        #expect(ChatTitle.make(from: inside) == "Покажи все мои подписки и обязательные платежи за прошлый")
        #expect(ChatTitle.make(from: word) == String(repeating: "a", count: 60) + "…")
    }
    
    @Test(arguments: [
        "今月のカフェとレストランの支出を先月と比べると、どのカテゴリーが一番増えたのか詳しく教えてください。それと来月の予算の目安も知りたいです。",
        "请告诉我这个月在咖啡馆和餐厅上的支出与上个月相比增加了多少，哪个类别增长最多，以及下个月应该如何控制预算才能存下更多的钱用于旅行计划",
        "ช่วยบอกหน่อยว่าเดือนนี้ฉันใช้เงินไปกับร้านกาแฟและร้านอาหารมากกว่าเดือนที่แล้วเท่าไหร่และหมวดไหนเพิ่มขึ้นมากที่สุดในปีนี้"
    ])
    func chatTitleWithoutSpacesEndsAtAWord(text: String) {
        let title = ChatTitle.make(from: text)
        
        #expect(text.count > 60)
        #expect(title.count <= 60)
        #expect(title.count > 30)
        #expect(text.hasPrefix(title))
        #expect(endsAtAWord(title, in: text))
    }
}
