//
//  LossyTransport.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

actor LossyTransport: SyncTransport {
    let server: MemorySyncServer
    var dropsLeft: Int
    
    init(server: MemorySyncServer, drops: Int) {
        self.server = server
        dropsLeft = drops
    }
    
    func pull(after cursor: Int64, epoch: Int64?, settingsAt: String?, limit: Int, stream: SyncStream) async throws -> SyncPage {
        try await server.pull(after: cursor, epoch: epoch, settingsAt: settingsAt, limit: limit, stream: stream)
    }
    
    func push(_ changes: [SyncChange], settings: [String: SyncValue]?, epoch: Int64, settingsAt: String?) async throws -> SyncPushResponse {
        let response = try await server.push(changes, settings: settings, epoch: epoch, settingsAt: settingsAt)
        guard dropsLeft > 0 else { return response }
        dropsLeft -= 1
        throw URLError(.timedOut)
    }
    
    func wipe() async throws -> Int64 {
        let epoch = try await server.wipe()
        guard dropsLeft > 0 else { return epoch }
        dropsLeft -= 1
        throw URLError(.timedOut)
    }
}
