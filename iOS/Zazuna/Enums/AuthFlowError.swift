//
//  AuthFlowError.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import Supabase

enum AuthFlowError: Error, Equatable {
    case invalidCredentials
    case invalidEmail
    case wrongPassword
    case passwordChanged
    case emailAlreadyRegistered
    case emailNotConfirmed
    case invalidCode
    case banned
    case weakPassword
    case passwordCharacters
    case leakedPassword
    case samePassword
    case reauthenticationNeeded
    case appleTaken
    case appleUnavailable
    case appleMismatch
    case appleConfirmationFailed
    case rateLimited
    case emailRateLimited
    case emailQuota
    case network
    case cancelled
    case unknown
    
    @MainActor
    var message: String {
        switch self {
        case .invalidCredentials: L10n("Auth.Error.credentials")
        case .invalidEmail: L10n("Auth.Field.invalidEmail")
        case .wrongPassword: L10n("Auth.Error.wrongPassword")
        case .passwordChanged: L10n("Auth.Error.passwordChanged")
        case .emailAlreadyRegistered: L10n("Auth.Error.registered")
        case .emailNotConfirmed: L10n("Auth.Error.notConfirmed")
        case .invalidCode: L10n("Auth.Error.code")
        case .banned: L10n("Auth.Error.banned")
        case .weakPassword: L10n("Auth.Error.weakPassword \(AuthValidator.minPasswordLength)")
        case .passwordCharacters: L10n("Auth.Error.passwordCharacters")
        case .leakedPassword: L10n("Auth.Error.leakedPassword")
        case .samePassword: L10n("Auth.Error.samePassword")
        case .reauthenticationNeeded: L10n("Auth.Error.reauthenticate")
        case .appleTaken: L10n("Auth.Error.appleTaken")
        case .appleUnavailable: L10n("Auth.Error.appleUnavailable")
        case .appleMismatch: L10n("Auth.Error.appleMismatch")
        case .appleConfirmationFailed: L10n("Auth.Error.appleConfirmation")
        case .rateLimited, .emailRateLimited: L10n("Auth.Error.rateLimited")
        case .emailQuota: L10n("Auth.Error.emailQuota")
        case .network: L10n("Auth.Error.network")
        case .cancelled, .unknown: L10n("Auth.Error.unknown")
        }
    }
    
    var isPasswordRejected: Bool {
        switch self {
        case .weakPassword, .passwordCharacters, .leakedPassword: true
        default: false
        }
    }
    
    private static let emailWord = "email"
    private static let secondsWord = "seconds"
    private static let emailAddressInvalid = ErrorCode("email_address_invalid")
    private static let pwnedReason = "pwned"
    private static let charactersReason = "characters"
    
    static func map(_ error: any Error) -> AuthFlowError {
        if let flow = error as? AuthFlowError { return flow }
        if error is CancellationError { return .cancelled }
        if error is Timeout.Expired { return .network }
        if let urlError = error as? URLError {
            return urlError.code == .cancelled ? .cancelled : .network
        }
        guard let authError = error as? AuthError else { return .unknown }
        if case .sessionMissing = authError { return .cancelled }
        if case .weakPassword(_, let reasons) = authError { return weakness(reasons) }
        switch authError.errorCode {
        case .invalidCredentials: return .invalidCredentials
        case .validationFailed:
            return authError.message.localizedCaseInsensitiveContains(emailWord) ? .invalidEmail : .unknown
        case emailAddressInvalid: return .invalidEmail
        case .emailExists, .userAlreadyExists: return .emailAlreadyRegistered
        case .emailNotConfirmed: return .emailNotConfirmed
        case .otpExpired: return .invalidCode
        case .userBanned: return .banned
        case .weakPassword: return .weakPassword
        case .samePassword: return .samePassword
        case .reauthenticationNeeded: return .reauthenticationNeeded
        case .identityAlreadyExists: return .appleTaken
        case .manualLinkingDisabled: return .appleUnavailable
        case .emailAddressNotAuthorized: return .emailQuota
        case .overEmailSendRateLimit:
            return authError.message.localizedCaseInsensitiveContains(secondsWord) ? .emailRateLimited : .emailQuota
        case .overRequestRateLimit: return .rateLimited
        default: return .unknown
        }
    }
    
    private static func weakness(_ reasons: [String]) -> AuthFlowError {
        if reasons.contains(pwnedReason) { return .leakedPassword }
        if reasons.contains(charactersReason) { return .passwordCharacters }
        return .weakPassword
    }
}
