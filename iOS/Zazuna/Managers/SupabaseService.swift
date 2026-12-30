//
//  SupabaseService.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import Supabase
import Synchronization

enum SupabaseService {
    static var functionsURL: URL {
        projectURL.appending(path: functionsPath)
    }
    
    static var publishableKey: String {
        projectKey
    }
    
    private static var projectURL: URL {
        if let url = URL(string: Plist.get(.supabaseURL)), url.host() != nil {
            return url
        }
        var components = URLComponents()
        components.scheme = secureScheme
        components.host = unconfiguredHost
        return components.url ?? .temporaryDirectory
    }
    
    private static var projectKey: String {
        Plist.get(.supabaseKey)
    }
    
    static let client = SupabaseClient(
        supabaseURL: projectURL,
        supabaseKey: projectKey,
        options: SupabaseClientOptions(
            auth: .init(storage: DeviceKeychainStorage(), storageKey: storageKey, emitLocalSessionAsInitialSession: true),
            global: .init(session: session)
        )
    )
    
    private static let rest = PostgrestClient(
        url: projectURL.appendingPathComponent("rest/v1"),
        headers: client.headers.filter { $0.key.caseInsensitiveCompare(authorizationHeader) != .orderedSame },
        logger: nil,
        fetch: { request in try await session.data(for: request) }
    )
    
    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = requestTimeout
        return URLSession(configuration: configuration)
    }()
    
    private static let storageKey = makeStorageKey()
    private static let requestTimeout: TimeInterval = 95
    private static let tokenTimeout: Duration = .seconds(20)
    private static let functionsPath = "functions/v1"
    private static let storagePrefix = "zazuna-auth-"
    private static let secureScheme = "https"
    private static let unconfiguredHost = "supabase.invalid"
    private static let authorizationHeader = "Authorization"
    private static let insufficientPrivilege = "42501"
    private static let tokenErrorPrefix = "PGRST3"
    private static let deniedStorageStatuses: Set<String> = ["401", "403"]
    private static let owner = Mutex<UUID?>(nil)
    private static let accessDenied = Mutex<(@Sendable (Bool) -> Void)?>(nil)
    
    static func setOwner(_ userID: UUID?) {
        owner.withLock { $0 = userID }
    }
    
    static func onAccessDenied(_ handler: @escaping @Sendable (_ isBanned: Bool) -> Void) {
        accessDenied.withLock { $0 = handler }
    }
    
    static func request<Value: Sendable>(
        timeout: Duration,
        _ operation: @escaping @Sendable (_ db: PostgrestClient, _ ownerID: String) async throws -> Value
    ) async throws -> Value {
        try await Timeout.run(after: timeout) {
            let session = try await ownerSession()
            var configuration = rest.configuration
            configuration.headers[authorizationHeader] = "Bearer \(session.accessToken)"
            do {
                return try await operation(PostgrestClient(configuration: configuration), session.user.id.uuidString.lowercased())
            } catch {
                if isDenied(error) {
                    accessDenied.withLock { $0 }?(false)
                }
                throw error
            }
        }
    }
    
    static func accessToken(refresh: Bool) async throws -> String {
        try await Timeout.run(after: tokenTimeout) {
            let session = refresh ? try await client.auth.refreshSession() : try await ownerSession()
            guard let expected = owner.withLock({ $0 }), session.user.id == expected else { throw SessionMismatch() }
            return session.accessToken
        }
    }
    
    static func makeEphemeralClient() -> SupabaseClient {
        SupabaseClient(
            supabaseURL: projectURL,
            supabaseKey: projectKey,
            options: SupabaseClientOptions(
                auth: .init(storage: MemoryAuthStorage(), autoRefreshToken: false, emitLocalSessionAsInitialSession: true)
            )
        )
    }
    
    private static func makeStorageKey() -> String {
        let key = AppStorageKey.installID.key
        let defaults = UserDefaults.standard
        if let id = defaults.string(forKey: key) {
            return storagePrefix + id
        }
        DeviceKeychainStorage.removeAll()
        let id = UUID().uuidString.lowercased()
        defaults.set(id, forKey: key)
        return storagePrefix + id
    }
    
    private static func ownerSession() async throws -> Session {
        let session: Session
        do {
            session = try await client.auth.session
        } catch let error as AuthError {
            if error.errorCode == .userBanned {
                accessDenied.withLock { $0 }?(true)
            }
            throw error
        }
        guard let expected = owner.withLock({ $0 }), session.user.id == expected else { throw SessionMismatch() }
        return session
    }
    
    private static func isDenied(_ error: any Error) -> Bool {
        if let error = error as? PostgrestError, let code = error.code {
            return code == insufficientPrivilege || code.hasPrefix(tokenErrorPrefix)
        }
        if let error = error as? StorageError, let status = error.statusCode {
            return deniedStorageStatuses.contains(status)
        }
        return false
    }
}

private struct SessionMismatch: Error {}

private final class MemoryAuthStorage: AuthLocalStorage {
    private let values = Mutex<[String: Data]>([:])
    
    func store(key: String, value: Data) throws {
        values.withLock { $0[key] = value }
    }
    
    func retrieve(key: String) throws -> Data? {
        values.withLock { $0[key] }
    }
    
    func remove(key: String) throws {
        values.withLock { $0[key] = nil }
    }
}
