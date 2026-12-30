//
//  AIConsentService.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Supabase

enum AIConsentService {
    private struct Params: Encodable, Sendable {
        let isGiven: Bool
        
        enum CodingKeys: String, CodingKey {
            case isGiven = "p_is_given"
        }
    }
    
    private static let function = "set_ai_consent"
    private static let timeout: Duration = .seconds(20)
    
    static func save(_ isGiven: Bool) async throws {
        try await SupabaseService.request(timeout: timeout) { db, _ in
            _ = try await db
                .rpc(function, params: Params(isGiven: isGiven))
                .execute()
        }
    }
}
