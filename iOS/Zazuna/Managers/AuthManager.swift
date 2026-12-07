//
//  AuthManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import Supabase

@MainActor
@Observable
final class AuthManager {
    var isSignedIn: Bool {
        state == .signedIn
    }
    
    var canUnlinkApple: Bool {
        isAppleAccount && hasPassword
    }
    
    var gate: AuthGate {
        switch state {
        case .checking: .checking
        case .signedOut: .signingIn
        case .signedIn where isFinishingSignUp: .signingIn
        case .signedIn where needsPassword: .needsPassword
        case .signedIn: .signedIn
        }
    }
    
    var notice: AuthNotice?
    
    private(set) var userID: UUID?
    private(set) var email: String?
    private(set) var isAppleAccount = false
    private(set) var hasPassword = false
    private(set) var appleUserID: String?
    
    private var state = AuthState.checking
    private var needsPassword = false
    private var isFinishingSignUp = false
    private var observeTask: Task<Void, Never>?
    private var validationTask: Task<Void, Never>?
    private var lastValidation: ContinuousClock.Instant?
    private var recovery: RecoverySession?
    private var lastAccessToken: String?
    
    static let shared = AuthManager()
    
    private let client = SupabaseService.client
    private let userData = UserDataManager.shared
    private let profile = ProfileManager.shared
    private let account = AccountService()
    private let accountStatus = AccountStatusService()
    private let keychain = DeviceKeychainStorage()
    private let keptTokenKey = "kept-access-token"
    private let appleNames = AppleNameStore()
    private let requestTimeout: Duration = .seconds(20)
    private let authTimeout: Duration = .seconds(25)
    private let codeTimeout: Duration = .seconds(45)
    private let validationInterval: Duration = .seconds(300)
    private let denialInterval: Duration = .seconds(60)
    private let tokenReserve: TimeInterval = 120
    private let passwordRetryDelays: [Duration] = [.zero, .seconds(1), .seconds(3)]
    private let appleProvider = "apple"
    private let emailProvider = "email"
    private let appleSubject = "sub"
    private let pendingPasswordKey = AppStorageKey.pendingPasswordAccount.key
    private let signUpNameKey = AppStorageKey.pendingSignUpName.key
    private let defaults = UserDefaults.standard
    
    private init() {}
    
    func start() {
        guard observeTask == nil else { return }
        observeTask = Task { [weak self] in
            guard let self else { return }
            for await (event, session) in self.client.auth.authStateChanges {
                self.handle(event, session: session)
            }
        }
        NetworkMonitor.shared.onReconnect { [weak self] in
            self?.revalidateIfNeeded()
            self?.checkKeptAccount()
        }
        SupabaseService.onAccessDenied { [weak self] isBanned in
            Task { @MainActor in
                self?.handleDenial(isBanned: isBanned)
            }
        }
    }
    
    func signUp(email: String, password: String, name: String) async throws(AuthFlowError) -> Bool {
        rememberSignUpName(name, for: email)
        let client = client
        let acceptedAt = Date.now.ISO8601Format()
        let response = try await perform {
            try await client.auth.signUp(
                email: email,
                password: password,
                data: ["terms_accepted_at": .string(acceptedAt)]
            )
        }
        if let session = response.session {
            activate(session.user)
            profile.acceptTerms()
            return false
        }
        guard !(response.user.identities ?? []).isEmpty else {
            defaults.removeObject(forKey: signUpNameKey)
            throw AuthFlowError.emailAlreadyRegistered
        }
        return true
    }
    
    func verifySignUp(email: String, code: String, password: String?) async throws(AuthFlowError) {
        isFinishingSignUp = true
        defer { isFinishingSignUp = false }
        if password != nil {
            defaults.set(email, forKey: pendingPasswordKey)
        }
        let session: Session?
        let client = client
        do {
            session = try await perform(timeout: codeTimeout) {
                try await client.auth.verifyOTP(email: email, token: code, type: .signup).session
            }
        } catch {
            guard error == .invalidCode, let password,
                  let restored = try? await perform({ try await client.auth.signIn(email: email, password: password) })
            else {
                if error != .network, error != .cancelled {
                    clearPendingPassword(email: email)
                }
                throw error
            }
            session = restored
        }
        guard let session else {
            clearPendingPassword(email: email)
            return
        }
        if let password {
            let userID = session.user.id
            let isSaved = await Task { await self.keepPassword(password, for: userID) }.value
            if isSaved {
                clearPendingPassword(email: email)
            }
        }
        guard client.auth.currentUser?.id == session.user.id else { return }
        activate(session.user)
        profile.acceptTerms()
    }
    
    func resendSignUpCode(email: String) async throws(AuthFlowError) {
        let client = client
        try await perform {
            try await client.auth.resend(email: email, type: .signup)
        }
    }
    
    func signIn(email: String, password: String) async throws(AuthFlowError) {
        let client = client
        let wasPending = defaults.string(forKey: pendingPasswordKey) == email
        if wasPending {
            defaults.removeObject(forKey: pendingPasswordKey)
        }
        let session: Session
        do {
            session = try await perform {
                try await client.auth.signIn(email: email, password: password)
            }
        } catch {
            if wasPending {
                defaults.set(email, forKey: pendingPasswordKey)
            }
            throw error
        }
        activate(session.user)
    }
    
    func signInWithApple(_ credential: AppleCredential, acceptsTerms: Bool) async throws(AuthFlowError) {
        if let name = credential.name {
            appleNames.save(name, for: credential.userID)
        }
        let client = client
        let credentials = OpenIDConnectCredentials(provider: .apple, idToken: credential.idToken, nonce: credential.nonce)
        let session = try await perform {
            try await client.auth.signInWithIdToken(credentials: credentials)
        }
        activate(session.user)
        if let name = appleNames.name(for: credential.userID) {
            profile.applyName(given: name.given, family: name.family)
            appleNames.remove(for: credential.userID)
        }
        if acceptsTerms {
            profile.acceptTerms()
        }
    }
    
    func requestPasswordReset(email: String) async throws(AuthFlowError) {
        let client = client
        try await perform {
            try await client.auth.resetPasswordForEmail(email)
        }
        dropRecovery()
    }
    
    func resetPassword(email: String, code: String, newPassword: String) async throws(AuthFlowError) {
        let ephemeral = try await recoveryClient(email: email, code: code)
        do {
            _ = try await perform {
                try await ephemeral.auth.update(user: UserAttributes(password: newPassword))
            }
        } catch {
            guard ephemeral.auth.currentSession != nil else {
                recovery = nil
                throw AuthFlowError.invalidCode
            }
            let flowError = AuthFlowError.map(error)
            guard flowError == .samePassword else { throw flowError }
        }
        recovery = nil
        clearPendingPassword(email: email)
        Task {
            try? await ephemeral.auth.signOut(scope: .local)
        }
        let client = client
        do {
            let session = try await perform {
                try await client.auth.signIn(email: email, password: newPassword)
            }
            activate(session.user)
        } catch {
            throw AuthFlowError.passwordChanged
        }
    }
    
    func setPassword(_ password: String) async throws(AuthFlowError) {
        let client = client
        do {
            _ = try await perform {
                try await client.auth.update(user: UserAttributes(password: password))
            }
        } catch {
            let flowError = AuthFlowError.map(error)
            guard flowError == .samePassword else { throw flowError }
        }
        clearPendingPassword(email: email)
    }
    
    func verifyPassword(_ password: String) async throws(AuthFlowError) {
        guard let email else { throw AuthFlowError.unknown }
        let ephemeral = SupabaseService.makeEphemeralClient()
        do {
            _ = try await perform {
                try await ephemeral.auth.signIn(email: email, password: password)
            }
        } catch {
            throw error == .invalidCredentials ? AuthFlowError.wrongPassword : error
        }
        Task {
            try? await ephemeral.auth.signOut(scope: .local)
        }
    }
    
    func changePassword(current: String, new: String) async throws(AuthFlowError) {
        guard current != new else { throw AuthFlowError.samePassword }
        try await verifyPassword(current)
        let client = client
        _ = try await perform(timeout: codeTimeout) {
            try await client.auth.update(user: UserAttributes(password: new))
        }
    }
    
    func linkApple(_ credential: AppleCredential) async throws(AuthFlowError) {
        guard !isAppleAccount else { return }
        let client = client
        let credentials = OpenIDConnectCredentials(provider: .apple, idToken: credential.idToken, nonce: credential.nonce)
        do {
            let session = try await perform {
                try await client.auth.linkIdentityWithIdToken(credentials: credentials)
            }
            updateDetails(session.user)
        } catch AuthFlowError.appleTaken {
            let session = try await perform {
                try await client.auth.refreshSession()
            }
            updateDetails(session.user)
            guard isAppleAccount else { throw AuthFlowError.appleTaken }
        }
    }
    
    func unlinkApple() async throws(AuthFlowError) {
        guard canUnlinkApple else { return }
        let client = client
        let provider = appleProvider
        try await perform {
            _ = try await client.auth.session
            try await client.auth.signOut(scope: .others)
            let identities = try await client.auth.userIdentities()
            if let apple = identities.first(where: { $0.provider == provider }) {
                try await client.auth.unlinkIdentity(apple)
            }
        }
        isAppleAccount = false
        appleUserID = nil
        Task {
            _ = try? await client.auth.refreshSession()
        }
    }
    
    func hasUnsyncedChanges() async -> Bool {
        await !userData.flush()
    }
    
    func signOut(keepsData: Bool = false) async {
        deactivate(keepsData: keepsData)
        try? await client.auth.signOut(scope: .local)
    }
    
    func revalidate() async {
        startValidation()
        await validationTask?.value
    }
    
    func watchSession() async {
        while (try? await Task.sleep(for: validationInterval)) != nil {
            await revalidate()
        }
    }
    
    func revalidateIfNeeded() {
        revalidate(olderThan: validationInterval)
    }
    
    func deleteAccount(password: String?, appleAuthorizationCode: String?) async throws(AuthFlowError) {
        do {
            try await removeAccount(password: password, appleAuthorizationCode: appleAuthorizationCode)
        } catch {
            if error == .banned {
                handleDenial(isBanned: true)
            }
            throw error
        }
    }
    
    private func removeAccount(password: String?, appleAuthorizationCode: String?) async throws(AuthFlowError) {
        guard let userID else { throw AuthFlowError.cancelled }
        let client = client
        var session = try await perform(timeout: requestTimeout) {
            try await client.auth.session
        }
        guard session.user.id == userID else { throw AuthFlowError.cancelled }
        if session.expiresAt - Date.now.timeIntervalSince1970 < tokenReserve {
            session = try await perform(timeout: requestTimeout) {
                try await client.auth.refreshSession()
            }
        }
        let token = session.accessToken
        if let password {
            do {
                try await verifyPassword(password)
            } catch {
                guard error == .wrongPassword, await isDeleted(token: token) else { throw error }
                await finishDeletion(of: userID, appleRevoked: nil)
                return
            }
        }
        let account = account
        let appleRevoked: Bool?
        do {
            let revoked = try await account.delete(appleAuthorizationCode: appleAuthorizationCode)
            appleRevoked = appleAuthorizationCode == nil ? revoked : revoked ?? false
        } catch {
            guard await isDeleted(token: token) else {
                if account.needsRevalidation(error) {
                    startValidation()
                }
                throw account.reason(for: error)
            }
            appleRevoked = appleAuthorizationCode == nil ? nil : false
        }
        await finishDeletion(of: userID, appleRevoked: appleRevoked)
    }
    
    private func handle(_ event: AuthChangeEvent, session: Session?) {
        switch event {
        case .initialSession:
            guard let session else {
                deactivate(keepsData: true)
                if userData.hasKeptChanges, notice == nil {
                    notice = .sessionEndedWithChanges
                }
                checkKeptAccount()
                return
            }
            activate(session.user)
            revalidateIfNeeded()
        case .signedIn:
            guard let session else { return }
            activate(session.user)
        case .tokenRefreshed, .userUpdated, .mfaChallengeVerified:
            guard let session else { return }
            if state == .checking {
                activate(session.user)
            } else if userID == session.user.id {
                updateDetails(session.user)
            } else {
                endSession(.sessionEnded)
                purgeStraySession()
            }
        case .signedOut, .userDeleted:
            endSession(.sessionEnded)
        case .passwordRecovery:
            break
        }
        if let session, session.user.id == userID {
            lastAccessToken = session.accessToken
        }
    }
    
    private func perform<Value: Sendable>(
        timeout: Duration? = nil,
        _ operation: @escaping @Sendable () async throws -> Value
    ) async throws(AuthFlowError) -> Value {
        do {
            return try await Timeout.run(after: timeout ?? authTimeout, operation: operation)
        } catch {
            throw AuthFlowError.map(error)
        }
    }
    
    private func recoveryClient(email: String, code: String) async throws(AuthFlowError) -> SupabaseClient {
        if let recovery, recovery.email == email, recovery.code == code {
            return recovery.client
        }
        dropRecovery()
        let ephemeral = SupabaseService.makeEphemeralClient()
        _ = try await perform(timeout: codeTimeout) {
            try await ephemeral.auth.verifyOTP(email: email, token: code, type: .recovery)
        }
        recovery = RecoverySession(email: email, code: code, client: ephemeral)
        return ephemeral
    }
    
    private func dropRecovery() {
        guard let stale = recovery?.client else { return }
        recovery = nil
        Task {
            try? await stale.auth.signOut(scope: .local)
        }
    }
    
    private func clearPendingPassword(email: String?) {
        guard let email, defaults.string(forKey: pendingPasswordKey) == email else { return }
        defaults.removeObject(forKey: pendingPasswordKey)
        if self.email == email {
            needsPassword = false
        }
    }
    
    private func keepPassword(_ password: String, for userID: UUID) async -> Bool {
        let client = client
        for delay in passwordRetryDelays {
            try? await Task.sleep(for: delay)
            guard client.auth.currentUser?.id == userID else { return false }
            do {
                _ = try await perform {
                    try await client.auth.update(user: UserAttributes(password: password))
                }
                return true
            } catch {
                if error == .samePassword { return true }
            }
        }
        return false
    }
    
    private func rememberSignUpName(_ name: String, for email: String) {
        let value = AuthValidator.normalizedName(name)
        guard !value.isEmpty else {
            defaults.removeObject(forKey: signUpNameKey)
            return
        }
        defaults.set([email.lowercased(): value], forKey: signUpNameKey)
    }
    
    private func applySignUpName(for email: String) {
        let names = defaults.dictionary(forKey: signUpNameKey) as? [String: String] ?? [:]
        guard let name = names[email.lowercased()] else { return }
        defaults.removeObject(forKey: signUpNameKey)
        profile.applyName(given: name, family: nil)
    }
    
    private func activate(_ user: User) {
        updateDetails(user)
        needsPassword = user.email != nil && defaults.string(forKey: pendingPasswordKey) == user.email
        if userID != user.id {
            userID = user.id
            lastValidation = nil
            SupabaseService.setOwner(user.id)
            userData.activate(userID: user.id)
            forgetKeptToken()
        }
        if let email = user.email {
            applySignUpName(for: email)
        }
        state = .signedIn
    }
    
    private func updateDetails(_ user: User) {
        email = user.email
        let identities = user.identities ?? []
        let providers = Set(identities.map(\.provider))
        isAppleAccount = providers.contains(appleProvider)
        hasPassword = providers.contains(emailProvider)
        let apple = identities.first { $0.provider == appleProvider }
        appleUserID = apple.map { $0.identityData?[appleSubject]?.stringValue ?? $0.id }
    }
    
    private func deactivate(keepsData: Bool = false) {
        userID = nil
        email = nil
        isAppleAccount = false
        hasPassword = false
        appleUserID = nil
        lastAccessToken = nil
        needsPassword = false
        lastValidation = nil
        SupabaseService.setOwner(nil)
        userData.deactivate(keepsFiles: keepsData)
        if !userData.hasKeptData {
            forgetKeptToken()
        }
        state = .signedOut
    }
    
    private func endSession(_ reason: AuthNotice) {
        guard state != .signedOut else { return }
        let wasSignedIn = state == .signedIn
        let token = lastAccessToken
        deactivate(keepsData: true)
        if let token, userData.hasKeptData {
            try? keychain.store(key: keptTokenKey, value: Data(token.utf8))
        }
        if reason == .sessionEnded, let token {
            confirmDeletion(token: token, notifies: wasSignedIn)
        } else if wasSignedIn {
            notice = reason
        }
    }
    
    private func handleDenial(isBanned: Bool) {
        if isBanned {
            startValidation()
        } else {
            revalidate(olderThan: denialInterval)
        }
    }
    
    private func revalidate(olderThan interval: Duration) {
        if let lastValidation, ContinuousClock.now - lastValidation < interval { return }
        startValidation()
    }
    
    private func startValidation() {
        guard state == .signedIn, validationTask == nil else { return }
        validationTask = Task { [weak self] in
            await self?.validateSessionOnServer()
            self?.validationTask = nil
        }
    }
    
    private func isDeleted(token: String) async -> Bool {
        let probe = SupabaseService.makeEphemeralClient()
        do {
            _ = try await Timeout.run(after: requestTimeout) {
                try await probe.auth.user(jwt: token)
            }
            return false
        } catch let error as AuthError {
            if error.errorCode == .userNotFound {
                return true
            }
            return await accountStatus.isDeleted(token: token) == true
        } catch {
            return false
        }
    }
    
    private func checkKeptAccount() {
        guard state == .signedOut, userData.hasKeptData, let data = try? keychain.retrieve(key: keptTokenKey) else { return }
        let token = String(decoding: data, as: UTF8.self)
        Task { [weak self] in
            guard let self, await accountStatus.isDeleted(token: token) == true else { return }
            guard state == .signedOut, userID == nil else { return }
            forgetNames()
            userData.deactivate(keepsFiles: false)
            forgetKeptToken()
            if notice == nil || notice == .sessionEndedWithChanges || notice == .sessionEnded {
                notice = .deleted
            }
        }
    }
    
    private func forgetKeptToken() {
        try? keychain.remove(key: keptTokenKey)
    }
    
    private func forgetNames() {
        appleNames.removeAll()
        defaults.removeObject(forKey: signUpNameKey)
    }
    
    private func finishDeletion(of deletedUserID: UUID, appleRevoked: Bool?) async {
        guard userID == nil || userID == deletedUserID else { return }
        forgetNames()
        clearPendingPassword(email: email)
        notice = appleRevoked == false ? .appleStillLinked : .deleted
        await signOut()
    }
    
    private func confirmDeletion(token: String, notifies: Bool) {
        Task { [weak self] in
            guard let self else { return }
            let isGone = await isDeleted(token: token)
            guard userID == nil else { return }
            if isGone {
                forgetNames()
                userData.deactivate(keepsFiles: false)
                forgetKeptToken()
            }
            if notifies, notice == nil {
                notice = isGone ? .deleted : (userData.hasKeptChanges ? .sessionEndedWithChanges : .sessionEnded)
            }
        }
    }
    
    private func purgeStraySession() {
        Task { [weak self] in
            try? await self?.client.auth.signOut(scope: .local)
        }
    }
    
    private func validateSessionOnServer() async {
        let client = client
        let expected = userID
        do {
            _ = try await Timeout.run(after: requestTimeout) {
                try await client.auth.refreshSession()
            }
            if userID == expected {
                lastValidation = .now
            }
        } catch let error as AuthError {
            guard Self.isRevoked(error), userID == expected else { return }
            endSession(error.errorCode == .userBanned ? .banned : .sessionEnded)
            try? await client.auth.signOut(scope: .local)
        } catch {
            return
        }
    }
    
    private static func isRevoked(_ error: AuthError) -> Bool {
        if case .sessionMissing = error { return true }
        let revoked: [ErrorCode] = [
            .sessionNotFound, .sessionExpired, .userNotFound, .userBanned,
            .refreshTokenNotFound, .refreshTokenAlreadyUsed
        ]
        return revoked.contains(error.errorCode)
    }
}

private struct RecoverySession {
    let email: String
    let code: String
    let client: SupabaseClient
}
