//
//  AppleCredential.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct AppleCredential: Sendable {
    let idToken: String
    let nonce: String
    let userID: String
    let name: PersonName?
    let authorizationCode: String?
}
