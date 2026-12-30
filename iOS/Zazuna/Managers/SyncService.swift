//
//  SyncService.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import Supabase

struct SyncService: SyncTransport {
    private struct PullParams: Encodable, Sendable {
        let cursor: Int64
        let epoch: Int64?
        let settingsAt: String?
        let limit: Int
        let appVersion: String
        let stream: String
        
        enum CodingKeys: String, CodingKey {
            case cursor = "p_cursor"
            case epoch = "p_epoch"
            case settingsAt = "p_settings_at"
            case limit = "p_limit"
            case appVersion = "p_app_version"
            case stream = "p_stream"
        }
    }
    
    private struct PushParams: Encodable, Sendable {
        let changes: [SyncChange]
        let settings: [String: SyncValue]?
        let epoch: Int64
        let settingsAt: String?
        let appVersion: String
        
        enum CodingKeys: String, CodingKey {
            case changes = "p_changes"
            case settings = "p_settings"
            case epoch = "p_epoch"
            case settingsAt = "p_settings_at"
            case appVersion = "p_app_version"
        }
    }
    
    private struct WipeParams: Encodable, Sendable {
        let appVersion: String
        
        enum CodingKeys: String, CodingKey {
            case appVersion = "p_app_version"
        }
    }
    
    private struct WipeResult: Decodable, Sendable {
        let epoch: Int64
    }
    
    private let timeout: Duration = .seconds(30)
    private let pullFunction = "sync_pull"
    private let pushFunction = "sync_push"
    private let wipeFunction = "wipe_user_data"
    private let updateRequiredCode = "update_required"
    private let upgradeRequiredStatus = 426
    private let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    
    func pull(after cursor: Int64, epoch: Int64?, settingsAt: String?, limit: Int, stream: SyncStream) async throws -> SyncPage {
        let function = pullFunction
        let params = PullParams(
            cursor: cursor,
            epoch: epoch,
            settingsAt: settingsAt,
            limit: limit,
            appVersion: appVersion,
            stream: stream.rawValue
        )
        
        return try await call { db in
            try await db
                .rpc(function, params: params)
                .execute()
                .value
        }
    }
    
    func push(_ changes: [SyncChange], settings: [String: SyncValue]?, epoch: Int64, settingsAt: String?) async throws -> SyncPushResponse {
        let function = pushFunction
        let params = PushParams(changes: changes, settings: settings, epoch: epoch, settingsAt: settingsAt, appVersion: appVersion)
        
        return try await call { db in
            try await db
                .rpc(function, params: params)
                .execute()
                .value
        }
    }
    
    func wipe() async throws -> Int64 {
        let function = wipeFunction
        let params = WipeParams(appVersion: appVersion)
        
        let result: WipeResult = try await call { db in
            try await db
                .rpc(function, params: params)
                .execute()
                .value
        }
        
        return result.epoch
    }
    
    private func call<Value: Sendable>(_ operation: @escaping @Sendable (PostgrestClient) async throws -> Value) async throws -> Value {
        do {
            return try await SupabaseService.request(timeout: timeout) { db, _ in
                try await operation(db)
            }
        } catch {
            if isUpdateRequired(error) { throw SyncUpdateRequired() }
            guard let refusal = error as? PostgrestError else { throw error }
            throw SyncRefused(code: refusal.code, details: String(describing: refusal))
        }
    }
    
    private func isUpdateRequired(_ error: any Error) -> Bool {
        if let error = error as? PostgrestError {
            return error.code == updateRequiredCode
        }
        if let error = error as? HTTPError {
            return error.response.statusCode == upgradeRequiredStatus
        }
        return false
    }
}
