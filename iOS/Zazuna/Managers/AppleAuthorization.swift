//
//  AppleAuthorization.swift
//  Zazuna
//
//  Created by GE-Developer
//

import AuthenticationServices
import Foundation

@MainActor
final class AppleAuthorization {
    private var nonce: String?
    
    func prepare(_ request: ASAuthorizationAppleIDRequest, asksForName: Bool = true) {
        let nonce = AppleSignIn.makeNonce()
        self.nonce = nonce
        request.requestedScopes = asksForName ? [.fullName, .email] : []
        request.nonce = AppleSignIn.sha256(nonce)
    }
    
    func credential(from result: Result<ASAuthorizationAppleIDCredential, any Error>) throws(AuthFlowError) -> AppleCredential {
        switch result {
        case .failure(let error):
            throw (error as? ASAuthorizationError)?.code == .canceled ? .cancelled : .unknown
        case .success(let apple):
            guard let tokenData = apple.identityToken,
                  let token = String(data: tokenData, encoding: .utf8),
                  let nonce
            else { throw .unknown }
            let name = PersonName(given: apple.fullName?.givenName, family: apple.fullName?.familyName)
            return AppleCredential(
                idToken: token,
                nonce: nonce,
                userID: apple.user,
                name: name.isEmpty ? nil : name,
                authorizationCode: apple.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
            )
        }
    }
}
