//
//  HookTransport.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

actor HookTransport: SyncTransport {
    let server: MemorySyncServer
    let hook: @MainActor @Sendable () -> Void
    private var isDone = false
    
    init(server: MemorySyncServer, hook: @escaping @MainActor @Sendable () -> Void) {
        self.server = server
        self.hook = hook
    }
    
    func pull(after cursor: Int64, epoch: Int64?, settingsAt: String?, limit: Int, stream: SyncStream) async throws -> SyncPage {
        try await server.pull(after: cursor, epoch: epoch, settingsAt: settingsAt, limit: limit, stream: stream)
    }
    
    func push(_ changes: [SyncChange], settings: [String: SyncValue]?, epoch: Int64, settingsAt: String?) async throws -> SyncPushResponse {
        let response = try await server.push(changes, settings: settings, epoch: epoch, settingsAt: settingsAt)
        if !isDone {
            isDone = true
            await hook()
        }
        return response
    }
    
    func wipe() async throws -> Int64 {
        try await server.wipe()
    }
}
