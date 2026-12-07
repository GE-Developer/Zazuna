//
//  DeviceKeychainStorage.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import Security
import Supabase

struct DeviceKeychainStorage: AuthLocalStorage {
    private static let service = "zazuna.auth"
    private static let legacyService = "supabase.gotrue.swift"
    
    func store(key: String, value: Data) throws {
        let query = Self.query(for: key)
        let attributes: [String: Any] = [
            kSecValueData as String: value,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        guard status == errSecItemNotFound else {
            try Self.check(status)
            return
        }
        let added = SecItemAdd(query.merging(attributes) { _, new in new } as CFDictionary, nil)
        if added == errSecDuplicateItem {
            try Self.check(SecItemUpdate(query as CFDictionary, attributes as CFDictionary))
        } else {
            try Self.check(added)
        }
    }
    
    func retrieve(key: String) throws -> Data? {
        var query = Self.query(for: key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status != errSecItemNotFound else { return nil }
        try Self.check(status)
        return result as? Data
    }
    
    func remove(key: String) throws {
        let status = SecItemDelete(Self.query(for: key) as CFDictionary)
        guard status != errSecItemNotFound else { return }
        try Self.check(status)
    }
    
    static func removeAll() {
        delete(service: service)
    }
    
    static func removeLegacySessions() {
        delete(service: legacyService)
    }
    
    private static func delete(service: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service
        ]
        SecItemDelete(query as CFDictionary)
    }
    
    private static func query(for key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
    }
    
    private static func check(_ status: OSStatus) throws {
        guard status == errSecSuccess else { throw KeychainFailure(status: status) }
    }
}

private struct KeychainFailure: Error {
    let status: OSStatus
}
