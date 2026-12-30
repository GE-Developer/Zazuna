//
//  ChatsHookTransport.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

actor ChatsHookTransport: SyncTransport {
    let server: MemorySyncServer
    let beforeChats: @MainActor @Sendable () async throws -> Void
    
    init(server: MemorySyncServer, beforeChats: @escaping @MainActor @Sendable () async throws -> Void) {
        self.server = server
        self.beforeChats = beforeChats
    }
    
    func pull(after cursor: Int64, epoch: Int64?, settingsAt: String?, limit: Int, stream: SyncStream) async throws -> SyncPage {
        if stream == .chats {
            try await beforeChats()
        }
        return try await server.pull(after: cursor, epoch: epoch, settingsAt: settingsAt, limit: limit, stream: stream)
    }
    
    func push(_ changes: [SyncChange], settings: [String: SyncValue]?, epoch: Int64, settingsAt: String?) async throws -> SyncPushResponse {
        try await server.push(changes, settings: settings, epoch: epoch, settingsAt: settingsAt)
    }
    
    func wipe() async throws -> Int64 {
        try await server.wipe()
    }
}
