//
//  AssistantStore.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData

@MainActor
@Observable
final class AssistantStore {
    @ObservationIgnored private var cachedHasChats: Bool?
    @ObservationIgnored private var cachedCounts: [UUID: Int] = [:]
    @ObservationIgnored private var seenStore: (generation: Int, isReady: Bool)
    
    private(set) var revision = 0
    
    let stack: CoreDataStack
    
    static let messageLimit = 200
    static let turnRoom = 12
    static let payloadLimit = 65_536
    
    private let chunkSize = 100
    
    init(stack: CoreDataStack = .shared) {
        self.stack = stack
        seenStore = (stack.storeGeneration, stack.isReady)
        stack.observeChanges { [weak self] in self?.storeChanged() }
    }
}

// MARK: - Reading
extension AssistantStore {
    func loadChats() async throws -> [ChatSummary] {
        let chats = try await stack.read { context in
            try Self.summaries(in: context)
        }
        let unseen = unseenChatIDs()
        
        return chats.map { chat in
            var chat = chat
            chat.isUnseen = unseen.contains(chat.id)
            return chat
        }
    }
    
    func loadMessages(of chatID: UUID) async throws -> [AssistantMessage] {
        try await stack.read { context in
            try Self.messages(of: chatID, in: context)
        }
    }
    
    func payload(of messageID: UUID) -> AssistantPayload? {
        (try? stack.first(AssistantMessageEntity.self, id: messageID))?.payload.map { AssistantPayload(jsonString: $0) }
    }
    
    func hasChats() -> Bool {
        _ = revision
        if let cachedHasChats { return cachedHasChats }
        
        let hasChats = ((try? stack.count(of: AssistantChatEntity.self)) ?? 0) > 0
        cachedHasChats = hasChats
        return hasChats
    }
    
    func messageCount(of chatID: UUID) -> Int {
        _ = revision
        if let cached = cachedCounts[chatID] { return cached }
        
        let count = (try? stack.count(of: AssistantMessageEntity.self, predicate: Self.predicate(ofChat: chatID))) ?? 0
        cachedCounts[chatID] = count
        return count
    }
    
    func chatExists(_ chatID: UUID) -> Bool {
        _ = revision
        return Log.assistant.attempt("Chat not read") { try stack.first(AssistantChatEntity.self, id: chatID) != nil } ?? false
    }
    
    func turn(id: UUID) -> AssistantTurnRecord? {
        _ = revision
        return (try? stack.first(AssistantTurnEntity.self, id: id))?.record
    }
    
    func turns(of chatID: UUID) -> [AssistantTurnRecord] {
        _ = revision
        return ((try? turnEntities(of: chatID)) ?? []).compactMap(\.record)
    }
    
    func unseenChatIDs() -> Set<UUID> {
        _ = revision
        let isUnseen = NSPredicate(format: "%K == YES", #keyPath(AssistantTurnEntity.isUnseen))
        let unseen: [UUID] = (try? stack.distinctValues(of: #keyPath(AssistantTurnEntity.chatID), in: AssistantTurnEntity.self, predicate: isUnseen)) ?? []
        guard !unseen.isEmpty else { return [] }
        
        let existing: [UUID] = (try? stack.distinctValues(of: "id", in: AssistantChatEntity.self, predicate: Self.predicate(ids: unseen))) ?? []
        return Set(existing)
    }
    
    private func turnEntities(of chatID: UUID) throws -> [AssistantTurnEntity] {
        try stack.fetch(
            AssistantTurnEntity.self,
            predicate: NSPredicate(format: "%K == %@", #keyPath(AssistantTurnEntity.chatID), chatID as NSUUID),
            sortedBy: [NSSortDescriptor(key: #keyPath(AssistantTurnEntity.createdAt), ascending: true)]
        )
    }
    
    private func entities<Entity: NSManagedObject>(_ type: Entity.Type, ids: [UUID]) throws -> [Entity] {
        try stack.fetch(type, predicate: Self.predicate(ids: ids), sortedBy: [])
    }
    
    nonisolated private static func summaries(in context: NSManagedObjectContext) throws -> [ChatSummary] {
        let request = NSFetchRequest<AssistantChatEntity>(entityName: String(describing: AssistantChatEntity.self))
        request.returnsObjectsAsFaults = false
        let activity = try lastActivity(in: context)
        
        return try context.fetch(request)
            .compactMap { chat -> ChatSummary? in
                guard var summary = chat.summary else { return nil }
                if let latest = activity[chat.objectID] {
                    summary.lastActivity = max(summary.lastActivity, latest)
                }
                return summary
            }
            .sorted { ($0.lastActivity, $0.id.uuidString) > ($1.lastActivity, $1.id.uuidString) }
    }
    
    nonisolated private static func lastActivity(in context: NSManagedObjectContext) throws -> [NSManagedObjectID: Date] {
        let chatKey = #keyPath(AssistantMessageEntity.chat)
        let latest = NSExpressionDescription()
        latest.name = "latest"
        latest.expression = NSExpression(forFunction: "max:", arguments: [NSExpression(forKeyPath: #keyPath(AssistantMessageEntity.createdAt))])
        latest.expressionResultType = .dateAttributeType
        
        let request = NSFetchRequest<NSDictionary>(entityName: String(describing: AssistantMessageEntity.self))
        request.resultType = .dictionaryResultType
        request.propertiesToGroupBy = [chatKey]
        request.propertiesToFetch = [chatKey, latest]
        
        var dates: [NSManagedObjectID: Date] = [:]
        
        for row in try context.fetch(request) {
            guard let chat = row[chatKey] as? NSManagedObjectID, let date = row[latest.name] as? Date else { continue }
            dates[chat] = date
        }
        
        return dates
    }
    
    nonisolated private static func messages(of chatID: UUID, in context: NSManagedObjectContext) throws -> [AssistantMessage] {
        let request = NSFetchRequest<AssistantMessageEntity>(entityName: String(describing: AssistantMessageEntity.self))
        request.predicate = predicate(ofChat: chatID)
        request.returnsObjectsAsFaults = false
        request.relationshipKeyPathsForPrefetching = [#keyPath(AssistantMessageEntity.chat)]
        
        return try context.fetch(request)
            .compactMap(\.record)
            .sorted { AssistantMessageRecord.isOrdered($0, $1) }
            .map { record in
                AssistantMessage(
                    id: record.id,
                    chatID: record.chatID,
                    order: record.order,
                    createdAt: record.createdAt,
                    payload: AssistantPayload(jsonString: record.payload)
                )
            }
    }
    
    nonisolated private static func predicate(ofChat chatID: UUID) -> NSPredicate {
        NSPredicate(format: "chat.id == %@", chatID as NSUUID)
    }
    
    nonisolated private static func predicate(ids: [UUID]) -> NSPredicate {
        NSPredicate(format: "id IN %@", ids.map { $0 as NSUUID })
    }
}

// MARK: - Writing
extension AssistantStore {
    func createChat(_ chatID: UUID, title: String, now: Date) throws {
        guard try stack.first(AssistantChatEntity.self, id: chatID) == nil else { return }
        
        try stack.save {
            AssistantChatEntity(context: stack.context).update(id: chatID, title: title, createdAt: now)
        }
        refresh()
    }
    
    @discardableResult
    func append(_ payload: AssistantPayload, id: UUID, to chatID: UUID, now: Date) throws -> AssistantMessage {
        guard let chat = try stack.first(AssistantChatEntity.self, id: chatID) else { throw AssistantStoreError.missingChat }
        
        let ofChat = NSPredicate(format: "%K == %@", #keyPath(AssistantMessageEntity.chat), chat)
        guard try stack.count(of: AssistantMessageEntity.self, predicate: ofChat) < Self.messageLimit else { throw AssistantStoreError.full }
        
        let text = try encoded(payload)
        let byOrder = [NSSortDescriptor(key: #keyPath(AssistantMessageEntity.order), ascending: false)]
        let last = try stack.fetch(AssistantMessageEntity.self, predicate: ofChat, sortedBy: byOrder, limit: 1).first
        let message = AssistantMessage(id: id, chatID: chatID, order: last.map { Int($0.order) + 1 } ?? 0, createdAt: now, payload: payload)
        
        try stack.save {
            AssistantMessageEntity(context: stack.context).update(from: message, payload: text, chat: chat)
        }
        refresh()
        return message
    }
    
    func replace(_ payload: AssistantPayload, of messageID: UUID) throws {
        guard let message = try stack.first(AssistantMessageEntity.self, id: messageID) else { throw AssistantStoreError.missingChat }
        
        let text = try encoded(payload)
        guard message.payload != text else { return }
        
        try stack.save {
            message.payload = text
        }
        refresh()
    }
    
    func delete(messageIDs: [UUID]) throws {
        guard !messageIDs.isEmpty else { return }
        
        try stack.save {
            try entities(AssistantMessageEntity.self, ids: messageIDs).forEach { stack.context.delete($0) }
        }
        refresh()
    }
    
    func deleteChat(_ chatID: UUID) async throws {
        defer { refresh() }
        
        let messageIDs: [UUID] = try stack.distinctValues(of: "id", in: AssistantMessageEntity.self, predicate: Self.predicate(ofChat: chatID))
        try await deleteInChunks(AssistantMessageEntity.self, ids: messageIDs)
        
        try stack.save {
            try entities(AssistantChatEntity.self, ids: [chatID]).forEach { stack.context.delete($0) }
            try turnEntities(of: chatID).forEach { stack.context.delete($0) }
        }
    }
    
    func saveTurn(_ turn: AssistantTurnRecord) throws {
        let entity = try stack.first(AssistantTurnEntity.self, id: turn.id) ?? AssistantTurnEntity(context: stack.context)
        
        try stack.save {
            try entity.update(from: turn)
        }
        refresh()
    }
    
    func deleteTurn(id: UUID) throws {
        guard try stack.delete(AssistantTurnEntity.self, id: id) else { return }
        refresh()
    }
    
    func chatsApplied() {
        if !stack.context.hasChanges {
            try? deleteOrphanTurns()
        }
        
        refresh()
    }
    
    func refresh() {
        cachedHasChats = nil
        cachedCounts = [:]
        revision += 1
    }
    
    private func storeChanged() {
        let current = (generation: stack.storeGeneration, isReady: stack.isReady)
        guard current != seenStore else { return }
        seenStore = current
        refresh()
    }
    
    private func encoded(_ payload: AssistantPayload) throws -> String {
        let text = try payload.jsonString()
        guard text.utf8.count <= Self.payloadLimit else { throw AssistantStoreError.tooLarge }
        return text
    }
    
    private func deleteInChunks<Entity: NSManagedObject>(_ type: Entity.Type, ids: [UUID]) async throws {
        try await stack.saveInChunks(ids, size: chunkSize) { chunk in
            try stack.save {
                try entities(type, ids: chunk).forEach { stack.context.delete($0) }
            }
        }
    }
    
    private func deleteOrphanTurns() throws {
        let chatIDs: Set<UUID> = try Set(stack.distinctValues(of: "id", in: AssistantChatEntity.self))
        let orphans = try stack.fetch(AssistantTurnEntity.self, sortedBy: []).filter { turn in
            turn.chatID.map { !chatIDs.contains($0) } ?? true
        }
        guard !orphans.isEmpty else { return }
        
        orphans.forEach { stack.context.delete($0) }
        try stack.save(mode: .untracked)
    }
}

// MARK: - Shared
extension AssistantStore {
    static var shared: AssistantStore {
        AppDependencies.scoped?.chats ?? live
    }
    
    private static let live = AssistantStore()
}
