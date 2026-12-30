//
//  AssistantSyncTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct AssistantSyncTests {
    private let stamp: Int64 = 5_000 << 10
    private let morning = Fixture.moment("2026-12-16", 9)
    private let millis: Int64 = 1_765_872_000_000
    
    private func device(_ tag: Int64) throws -> CoreDataStack {
        try Fixture.syncDevice(tag)
    }
    
    @discardableResult
    private func sync(_ stack: CoreDataStack, _ transport: any SyncTransport, pushOnly: Bool = false) async throws -> Bool {
        try await SyncPass(stack: stack, transport: transport, settings: nil, pushOnly: pushOnly) { true }.run()
    }
    
    private func payment(in stack: CoreDataStack) throws -> UUID {
        let id = UUID()
        let payment = PaymentEntity(context: stack.context)
        payment.id = id
        payment.name = "Netflix"
        payment.amount = 9.99
        payment.currencyCode = "USD"
        payment.createdAt = morning
        try stack.save()
        return id
    }
    
    private func chatChange(_ id: UUID, at stamp: Int64) -> SyncChange {
        SyncChange(entity: SyncEntity.chat.rawValue, id: id, kind: .insert, stamp: stamp, fields: ["title": .string("Кафе"), "createdAt": .int(millis)], stamps: nil)
    }
    
    private func messageChange(_ id: UUID, in chatID: UUID, at stamp: Int64) -> SyncChange {
        SyncChange(entity: SyncEntity.chatMessage.rawValue, id: id, kind: .insert, stamp: stamp, fields: [
            "chatID": .string(chatID.uuidString.lowercased()),
            "order": .int(0),
            "createdAt": .int(millis),
            "payload": .string("{\"notice\":{}}")
        ], stamps: nil)
    }
    
    private func quotedMessages(_ count: Int, quotes: Int) -> [SyncChange] {
        let text = String(repeating: "\"", count: quotes)
        
        return (0..<count).map { index in
            SyncChange(entity: SyncEntity.chatMessage.rawValue, id: UUID(), kind: .insert, stamp: stamp + Int64(index), fields: [
                "chatID": .string(UUID().uuidString.lowercased()),
                "order": .int(Int64(index)),
                "createdAt": .int(millis),
                "payload": .string(text)
            ], stamps: ["chatID": stamp, "order": stamp, "createdAt": stamp, "payload": stamp])
        }
    }
    
    @Test func chatAndMessagesTravelWithTheirFieldsParentsFirst() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let chat = try seededChat(in: AssistantStore(stack: phone), messages: 2)
        
        try await sync(phone, server)
        try await sync(tablet, server)
        
        let chatRecord = try #require(await server.record("chat", chat.id))
        let messageRecord = try #require(await server.record("chatMessage", chat.messages[0].id))
        
        #expect(Set(chatRecord.payload.keys) == ["title", "createdAt"])
        #expect(chatRecord.payload["title"] == .string("Кафе в ноябре"))
        #expect(Set(messageRecord.payload.keys) == ["chatID", "order", "createdAt", "payload"])
        #expect(messageRecord.payload["chatID"] == .string(chat.id.uuidString.lowercased()))
        #expect(messageRecord.payload["order"] == .int(0))
        #expect(chatRecord.seq < messageRecord.seq)
        #expect(try await AssistantStore(stack: tablet).loadMessages(of: chat.id) == chat.messages)
        #expect(phone.pendingChanges() == 0)
        #expect(tablet.pendingChanges() == 0)
    }
    
    @Test func messageWaitsForItsChatAndIsLinkedWhenItArrives() async throws {
        let server = MemorySyncServer()
        let tablet = try device(2)
        let chatID = UUID()
        let messageID = UUID()
        _ = try await server.inject([messageChange(messageID, in: chatID, at: stamp)])
        
        try await sync(tablet, server)
        
        #expect(try tablet.first(AssistantMessageEntity.self, id: messageID) == nil)
        #expect(try tablet.parkedCount() == 1)
        
        _ = try await server.inject([chatChange(chatID, at: stamp + 1)])
        try await sync(tablet, server)
        
        #expect(try tablet.first(AssistantMessageEntity.self, id: messageID)?.chat?.id == chatID)
        #expect(try tablet.parkedCount() == 0)
        #expect(tablet.pendingChanges() == 0)
    }
    
    @Test func parkedMessageOfAChatDeletedElsewhereIsDroppedAtTheEndOfTheChatsStream() async throws {
        let server = MemorySyncServer()
        let tablet = try device(2)
        let chatID = UUID()
        _ = try await server.inject([messageChange(UUID(), in: chatID, at: stamp)])
        try await sync(tablet, server)
        
        #expect(try tablet.parkedCount() == 1)
        
        _ = try await server.inject([
            chatChange(chatID, at: stamp + 1),
            SyncChange(entity: SyncEntity.chat.rawValue, id: chatID, kind: .delete, stamp: stamp + 2, fields: nil, stamps: nil)
        ])
        try await sync(tablet, server)
        
        #expect(try tablet.parkedCount() == 0)
        #expect(try tablet.count(of: AssistantChatEntity.self) == 0)
        #expect(try tablet.count(of: AssistantMessageEntity.self) == 0)
        #expect(tablet.pendingChanges() == 0)
    }
    
    @Test func resetZeroesBothCursors() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        _ = try payment(in: phone)
        _ = try seededChat(in: AssistantStore(stack: phone), messages: 1)
        try await sync(phone, server)
        let synced = try SyncOutbox(context: phone.context).state()
        
        #expect(synced.cursor == 1)
        #expect(synced.chatCursor == 3)
        
        try phone.resetData(epoch: 7)
        let reset = try SyncOutbox(context: phone.context).state()
        
        #expect(reset.cursor == 0)
        #expect(reset.chatCursor == 0)
        #expect(reset.epoch == 7)
    }
    
    @Test func deletedChatsSendMessagesFirstAndTheOtherDeviceSendsNothingBack() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let chat = try seededChat(in: AssistantStore(stack: phone), messages: 3)
        try await sync(phone, server)
        try await sync(tablet, server)
        
        #expect(try tablet.count(of: AssistantMessageEntity.self) == 3)
        
        try await AssistantStore(stack: phone).deleteChat(chat.id)
        try await sync(phone, server)
        let pushes = await server.pushes
        try await sync(tablet, server)
        
        let chatRecord = try #require(await server.record("chat", chat.id))
        
        for message in chat.messages {
            let record = try #require(await server.record("chatMessage", message.id))
            #expect(record.deleted)
            #expect(record.seq < chatRecord.seq)
        }
        
        #expect(chatRecord.deleted)
        #expect(try tablet.count(of: AssistantChatEntity.self) == 0)
        #expect(try tablet.count(of: AssistantMessageEntity.self) == 0)
        #expect(tablet.pendingChanges() == 0)
        #expect(await server.pushes == pushes)
    }
    
    @Test func chatsPageTellsOnlyTheChatsStore() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let phoneChats = AssistantStore(stack: phone)
        _ = try seededChat(in: phoneChats, messages: 2)
        try await sync(phone, server)
        try await sync(tablet, server)
        _ = try seededChat(in: phoneChats, messages: 1)
        try await sync(phone, server)
        var recordApplies = 0
        var chatApplies = 0
        
        _ = try await SyncPass(stack: tablet, transport: server, settings: nil, didApply: { recordApplies += 1 }, didApplyChats: { chatApplies += 1 }) { true }.run()
        
        #expect(recordApplies == 0)
        #expect(chatApplies == 1)
        #expect(try tablet.count(of: AssistantChatEntity.self) == 2)
        #expect(try tablet.count(of: AssistantMessageEntity.self) == 3)
    }
    
    @Test func everyPullNamesItsStream() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        
        try await sync(phone, server)
        _ = try payment(in: phone)
        try await sync(phone, server, pushOnly: true)
        
        #expect(await server.streams == [.records, .records, .chats])
    }
    
    @Test func pushSizerKeepsEveryCallUnderTheServerCap() throws {
        let changes = quotedMessages(35, quotes: 60_000)
        let batches = SyncPushSizer.batches(of: changes, cap: 1_500_000, change: { $0 })
        
        #expect(try JSONEncoder().encode(changes).count > 2_100_000)
        #expect(batches.count == 3)
        #expect(batches.flatMap { $0 } == changes)
        #expect(SyncPushSizer.size(of: changes[0]) >= 2 * 60_000)
        
        for batch in batches {
            #expect(batch.reduce(0) { $0 + SyncPushSizer.size(of: $1) } <= 1_500_000)
            #expect(try JSONEncoder().encode(batch).count < 2_097_152)
        }
    }
    
    @Test func memoryServerRefusesACallOverTwoMegabytesWhole() async throws {
        let server = MemorySyncServer()
        
        await #expect(throws: URLError.self) {
            try await server.inject(quotedMessages(20, quotes: 60_000))
        }
        #expect(await server.records.isEmpty)
    }
    
    @Test func chatsOverTheCallCapArePushedInSeveralCalls() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let store = AssistantStore(stack: phone)
        let chatID = UUID()
        let quotes = AssistantPayload.question(AssistantQuestion(text: String(repeating: "\"", count: 30_000)))
        try store.createChat(chatID, title: "Кавычки", now: morning)
        
        for index in 0..<40 {
            try store.append(quotes, id: UUID(), to: chatID, now: morning.addingTimeInterval(TimeInterval(index)))
        }
        
        try await sync(phone, server)
        
        #expect(await server.records.count == 41)
        #expect(await server.pushes >= 4)
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func failedChatsPageLeavesThePassASuccess() async throws {
        let server = MemorySyncServer()
        let tablet = try device(2)
        let pulledID = UUID()
        let addedID = UUID()
        let created = morning
        _ = try await server.inject([
            SyncChange(entity: SyncEntity.payment.rawValue, id: pulledID, kind: .insert, stamp: stamp, fields: ["name": .string("Netflix"), "kind": .string("subscription")], stamps: nil)
        ])
        let transport = ChatsHookTransport(server: server) {
            let payment = PaymentEntity(context: tablet.context)
            payment.id = addedID
            payment.name = "Spotify"
            payment.currencyCode = "USD"
            payment.createdAt = created
            try tablet.save()
            throw URLError(.badServerResponse)
        }
        
        let changed = try await sync(tablet, transport)
        
        #expect(changed)
        #expect(try tablet.first(PaymentEntity.self, id: pulledID) != nil)
        #expect(await server.record("payment", addedID) != nil)
        #expect(try SyncOutbox(context: tablet.context).state().chatCursor == 0)
        #expect(tablet.pendingChanges() == 0)
        #expect(!tablet.context.hasChanges)
    }
    
    @Test func resetFromTheChatsStreamStillResets() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        try await sync(phone, server)
        let transport = ChatsHookTransport(server: server) {
            _ = try await server.wipe()
        }
        
        await #expect(throws: SyncReset.self) {
            try await sync(phone, transport)
        }
        #expect(!phone.context.hasChanges)
    }
}
