//
//  SyncTransport.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

protocol SyncTransport: Sendable {
    func pull(after cursor: Int64, epoch: Int64?, settingsAt: String?, limit: Int, stream: SyncStream) async throws -> SyncPage
    func push(_ changes: [SyncChange], settings: [String: SyncValue]?, epoch: Int64, settingsAt: String?) async throws -> SyncPushResponse
    func wipe() async throws -> Int64
}
