//
//  AppleSignIn.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CryptoKit
import Foundation

enum AppleSignIn {
    private static let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-._")
    private static let nonceLength = 32
    
    static func makeNonce() -> String {
        var generator = SystemRandomNumberGenerator()
        return String((0..<nonceLength).map { _ in charset[Int.random(in: 0..<charset.count, using: &generator)] })
    }
    
    static func sha256(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
