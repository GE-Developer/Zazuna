//
//  ScriptedTransport.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

actor ScriptedTransport: SyncTransport {
    enum WipeAnswer {
        case delivered
        case lost
        case lostThenOffline
        case refused
    }
    
    let server: MemorySyncServer
    
    private(set) var pulls = 0
    private var pullFailures: Int
    private var isOffline = false
    private var answer = WipeAnswer.delivered
    private let pullGate: Gate?
    private let wipeGate: Gate?
    
    init(server: MemorySyncServer, pullFailures: Int = 0, pullGate: Gate? = nil, wipeGate: Gate? = nil) {
        self.server = server
        self.pullFailures = pullFailures
        self.pullGate = pullGate
        self.wipeGate = wipeGate
    }
    
    func setOffline(_ value: Bool) {
        isOffline = value
    }
    
    func setWipeAnswer(_ value: WipeAnswer) {
        answer = value
    }
    
    func pull(after cursor: Int64, epoch: Int64?, settingsAt: String?, limit: Int, stream: SyncStream) async throws -> SyncPage {
        guard !isOffline else { throw URLError(.notConnectedToInternet) }
        pulls += 1
        
        guard pullFailures == 0 else {
            pullFailures -= 1
            throw URLError(.timedOut)
        }
        
        await pullGate?.pass()
        return try await server.pull(after: cursor, epoch: epoch, settingsAt: settingsAt, limit: limit, stream: stream)
    }
    
    func push(_ changes: [SyncChange], settings: [String: SyncValue]?, epoch: Int64, settingsAt: String?) async throws -> SyncPushResponse {
        guard !isOffline else { throw URLError(.notConnectedToInternet) }
        return try await server.push(changes, settings: settings, epoch: epoch, settingsAt: settingsAt)
    }
    
    func wipe() async throws -> Int64 {
        guard !isOffline else { throw URLError(.notConnectedToInternet) }
        await wipeGate?.pass()
        
        switch answer {
        case .delivered:
            return try await server.wipe()
        case .lost:
            _ = try await server.wipe()
            throw URLError(.timedOut)
        case .lostThenOffline:
            _ = try await server.wipe()
            isOffline = true
            throw URLError(.networkConnectionLost)
        case .refused:
            throw URLError(.badServerResponse)
        }
    }
}
