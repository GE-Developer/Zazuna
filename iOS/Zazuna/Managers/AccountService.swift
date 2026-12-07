//
//  AccountService.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import Supabase

struct AccountService: Sendable {
    private let client = SupabaseService.client
    private let function = "delete-account"
    private let timeout: Duration = .seconds(60)
    private let appleMismatchCode = "apple_mismatch"
    private let appleCodeRequiredCode = "apple_code_required"
    private let appleCodeInvalidCode = "apple_code_invalid"
    private let bannedCode = "banned"
    private let unauthorizedStatus = 401
    
    func delete(appleAuthorizationCode: String?) async throws -> Bool? {
        let client = client
        let function = function
        let request = DeleteAccountRequest(appleAuthorizationCode: appleAuthorizationCode)
        let response: DeleteAccountResponse = try await Timeout.run(after: timeout) {
            try await client.functions.invoke(function, options: FunctionInvokeOptions(body: request))
        }
        guard response.deleted == true else { throw DeletionNotConfirmed() }
        return response.appleRevoked
    }
    
    func reason(for error: any Error) -> AuthFlowError {
        guard let code = failureCode(of: error) else { return AuthFlowError.map(error) }
        switch code {
        case appleMismatchCode: return .appleMismatch
        case appleCodeRequiredCode, appleCodeInvalidCode: return .appleConfirmationFailed
        case bannedCode: return .banned
        default: return .unknown
        }
    }
    
    func needsRevalidation(_ error: any Error) -> Bool {
        guard case let .httpError(status, _)? = error as? FunctionsError else { return false }
        return status == unauthorizedStatus || failureCode(of: error) == appleCodeRequiredCode
    }
    
    private func failureCode(of error: any Error) -> String? {
        guard case let .httpError(_, data)? = error as? FunctionsError else { return nil }
        return (try? JSONDecoder().decode(DeleteAccountFailure.self, from: data))?.error
    }
}

private struct DeletionNotConfirmed: Error {}

private struct DeleteAccountRequest: Encodable, Sendable {
    let appleAuthorizationCode: String?
    
    private enum CodingKeys: String, CodingKey {
        case appleAuthorizationCode = "apple_authorization_code"
    }
}

private struct DeleteAccountResponse: Decodable, Sendable {
    let deleted: Bool?
    let appleRevoked: Bool?
    
    private enum CodingKeys: String, CodingKey {
        case deleted
        case appleRevoked = "apple_revoked"
    }
}

private struct DeleteAccountFailure: Decodable, Sendable {
    let error: String
}
