//
//  AccountStatusService.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import Supabase

struct AccountStatusService: Sendable {
    private struct Status: Decodable, Sendable {
        let deleted: Bool
    }
    
    private let client = SupabaseService.client
    private let function = "account-status"
    private let timeout: Duration = .seconds(20)
    
    func isDeleted(token: String) async -> Bool? {
        let client = client
        let function = function
        let options = FunctionInvokeOptions(headers: ["Authorization": "Bearer \(token)"])
        
        do {
            let status: Status = try await Timeout.run(after: timeout) {
                try await client.functions.invoke(function, options: options)
            }
            return status.deleted
        } catch {
            Log.account.failure("Account status not received", error)
            return nil
        }
    }
}
