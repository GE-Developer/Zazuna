//
//  AIManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AIManager {
    var importAvailability: AIAvailability {
        availability(for: AITask.importProbe.rawValue)
    }
    
    var assistantAvailability: AIAvailability {
        availability(for: AITask.chat.rawValue)
    }
    
    var isAssistantShown: Bool {
        access.isShown(AITask.chat.rawValue, remembered: defaults.bool(forKey: AppStorageKey.assistantShown.key))
    }
    
    var language: String {
        let id = languages.currentLanguageID
        return id.wholeMatch(of: languagePattern) == nil ? fallbackLanguage : id
    }
    
    private(set) var quota: AIQuota? {
        didSet { rememberQuota() }
    }
    
    private(set) var hasConsent: Bool {
        didSet { defaults.set(hasConsent, forKey: AppStorageKey.aiConsent.key) }
    }
    
    private(set) var isUpdateRequired = false
    
    private var quotaTask: Task<Void, Never>?
    private var quotaLoadedAt: Date?
    
    private var access: AIAccess {
        AIAccess(isPremium: purchases.isPremium, isGiftActive: purchases.isGiftActive, isUpdateRequired: isUpdateRequired, quota: quota)
    }
    
    private var today: String {
        Calendar.zazuna.dayString(from: AppDependencies.now)
    }
    
    let refreshPlan: @MainActor () async -> Void
    
    private let saveConsent: @MainActor (Bool) async throws -> Void
    private let client: AIClient
    private let purchases: PurchaseManager
    private let categoryStore: CategoryStore
    private let defaults: UserDefaults
    private let languages = LanguageManager.shared
    private let background = BackgroundTaskManager.shared
    private let quotaMaxAge: TimeInterval = 60
    private let backgroundName = "Zazuna.ai"
    private let fallbackLanguage = "en"
    private let languagePattern = /^[a-z]{2,3}(-[A-Za-z0-9]{2,8})?$/
    private let categoryLimit = 200
    private let nameLimit = 60
    private let importKinds: [CategoryKind] = [.spending, .income, .subscription, .expense]
    
    init(
        client: AIClient,
        purchases: PurchaseManager = .shared,
        categories: CategoryStore = .shared,
        defaults: UserDefaults = .standard,
        refreshPlan: @escaping @MainActor () async -> Void,
        saveConsent: @escaping @MainActor (Bool) async throws -> Void
    ) {
        self.client = client
        self.purchases = purchases
        self.defaults = defaults
        self.refreshPlan = refreshPlan
        self.saveConsent = saveConsent
        categoryStore = categories
        hasConsent = defaults.bool(forKey: AppStorageKey.aiConsent.key)
    }
}

// MARK: - Availability
extension AIManager {
    func availability(for task: String) -> AIAvailability {
        access.availability(for: task)
    }
}

// MARK: - Quota
extension AIManager {
    func refreshQuota(force: Bool = false) {
        guard purchases.isPremium else { return }
        loadQuota(force: force)
    }
    
    func loadQuota(force: Bool = false) {
        guard quotaTask == nil else { return }
        if !force, let quotaLoadedAt, AppDependencies.now.timeIntervalSince(quotaLoadedAt) < quotaMaxAge { return }
        
        let client = client
        quotaTask = Task {
            do throws(AIFailure) {
                let quota = try await client.quota()
                guard !Task.isCancelled else { return }
                isUpdateRequired = false
                self.quota = quota
                quotaLoadedAt = AppDependencies.now
            } catch {
                guard !Task.isCancelled else { return }
                remember(error)
            }
            quotaTask = nil
        }
    }
    
    func reset() {
        quotaTask?.cancel()
        quotaTask = nil
        quota = nil
        quotaLoadedAt = nil
        hasConsent = false
    }
    
    private func remember(_ failure: AIFailure) {
        switch failure.code {
        case .updateRequired:
            isUpdateRequired = true
            quotaLoadedAt = AppDependencies.now
        case .consentRequired:
            remember(hasConsent: false)
        default:
            break
        }
    }
    
    private func remember(hasConsent: Bool) {
        self.hasConsent = hasConsent
        quota?.hasConsent = hasConsent
    }
    
    private func rememberQuota() {
        guard let quota else { return }
        if hasConsent != quota.hasConsent {
            hasConsent = quota.hasConsent
        }
        defaults.set(assistantAvailability != .hidden, forKey: AppStorageKey.assistantShown.key)
    }
}

// MARK: - Consent
extension AIManager {
    func setConsent(_ isGiven: Bool) async throws {
        try await saveConsent(isGiven)
        quotaTask?.cancel()
        quotaTask = nil
        remember(hasConsent: isGiven)
        loadQuota(force: true)
    }
}

// MARK: - Contexts
extension AIManager {
    func receiptContext() -> (context: AIContext, categories: [Int: UUID]) {
        let list = Array(categoryStore.categories(of: .spending).prefix(categoryLimit))
        var categories: [AICategory] = []
        var ids: [Int: UUID] = [:]
        
        for (index, category) in list.enumerated() {
            let name = AIText.clean(category.title, limit: nameLimit)
            guard !name.isEmpty else { continue }
            categories.append(AICategory(i: index, name: name))
            ids[index] = category.id
        }
        
        let context = AIContext(language: language, today: today, categories: categories)
        return (context, ids)
    }
    
    func importContext() -> (context: AIContext, categories: [Int: AICategoryRef]) {
        var categories: [AICategory] = []
        var ids: [Int: AICategoryRef] = [:]
        for kind in importKinds {
            for category in categoryStore.categories(of: kind) where categories.count < categoryLimit {
                let name = AIText.clean(category.title, limit: nameLimit)
                guard !name.isEmpty else { continue }
                let index = categories.count
                categories.append(AICategory(i: index, name: name, kind: KindCode(kind).rawValue))
                ids[index] = AICategoryRef(id: category.id, kind: kind)
            }
        }
        
        let context = AIContext(language: language, today: today, categories: categories)
        return (context, ids)
    }
}

// MARK: - Sending
extension AIManager {
    func send<Payload: Decodable & Sendable>(
        _ body: Data,
        as payload: Payload.Type,
        policy: AIRetryPolicy = .task,
        refreshesQuota: Bool = true
    ) async throws(AIFailure) -> AIEnvelope<Payload> {
        background.hold(backgroundName)
        defer { background.release(backgroundName) }
        
        let envelope: AIEnvelope<Payload>
        do {
            envelope = try await client.send(body, policy: policy, as: payload)
        } catch {
            remember(error)
            throw error
        }
        
        if let usage = envelope.quota, var quota {
            switch usage.group {
            case "import": quota.imports = usage
            case "chat": quota.chat = usage
            default: quota.quick = usage
            }
            self.quota = quota
        } else if refreshesQuota {
            refreshQuota(force: true)
        }
        return envelope
    }
}

// MARK: - Shared
extension AIManager {
    static var shared: AIManager {
        AppDependencies.scoped?.ai ?? live
    }
}
