//
//  PagedTransport.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

actor PagedTransport: SyncTransport {
    let server: MemorySyncServer
    
    init(server: MemorySyncServer) {
        self.server = server
    }
    
    func pull(after cursor: Int64, epoch: Int64?, settingsAt: String?, limit: Int, stream: SyncStream) async throws -> SyncPage {
        try await server.pull(after: cursor, epoch: epoch, settingsAt: settingsAt, limit: 1, stream: stream)
    }
    
    func push(_ changes: [SyncChange], settings: [String: SyncValue]?, epoch: Int64, settingsAt: String?) async throws -> SyncPushResponse {
        try await server.push(changes, settings: settings, epoch: epoch, settingsAt: settingsAt)
    }
    
    func wipe() async throws -> Int64 {
        try await server.wipe()
    }
}
