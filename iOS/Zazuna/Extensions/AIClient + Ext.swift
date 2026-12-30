//
//  AIClient + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension AIClient {
    static let assistant = service("ai")
    static let owner = service("owner")
    
    private static func service(_ name: String) -> AIClient {
        AIClient(
            endpoint: SupabaseService.functionsURL.appending(path: name),
            apiKey: SupabaseService.publishableKey,
            token: { refresh in try await SupabaseService.accessToken(refresh: refresh) }
        )
    }
}
