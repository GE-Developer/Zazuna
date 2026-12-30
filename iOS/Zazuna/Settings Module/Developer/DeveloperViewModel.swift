//
//  DeveloperViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class DeveloperViewModel {
    var password = ""
    var balance = AmountInput(nil)
    var isEnteringBalance = false
    var errorMessage: String?
    
    var isSubscribedOnly = false {
        didSet { haptics.play(.selection) }
    }
    
    var testTier: PremiumTier? {
        get { purchases.testTier }
        set {
            purchases.testTier = newValue
            haptics.play(.success)
        }
    }
    
    var canUnlock: Bool {
        !password.isEmpty && !isChecking
    }
    
    var canSaveBalance: Bool {
        balance.value.map { $0 <= maxBalance } ?? false
    }
    
    var people: [OwnerPersonItem] {
        let people = report?.people ?? []
        return isSubscribedOnly ? people.filter { $0.isSubscribed } : people
    }
    
    var peopleFooter: String? {
        isSubscribedOnly ? nil : report?.footer
    }
    
    private(set) var report: OwnerReportItem?
    private(set) var message: String?
    private(set) var errorTitle = ""
    private(set) var isChecking = false
    private(set) var isSaving = false
    
    private var acceptedPassword = ""
    private var generation = 0
    private var leftAt: Date?
    
    let title = "Developer Mode"
    let notice = "If you have landed on this screen by accident, please leave it. This area is meant only for debugging and internal testing."
    let passwordTitle = "Password"
    let unlockTitle = "Unlock"
    let lockTitle = "Lock"
    let registeredTitle = "Registered"
    let subscribedTitle = "Subscribed"
    let costTitle = "Spent on AI"
    let tokensTitle = "Tokens"
    let openAITitle = "Left on OpenAI"
    let balanceTitle = "OpenAI Balance"
    let balanceMessage = "The number shown now in Billing on platform.openai.com"
    let balancePlaceholder = "Balance in USD"
    let cancelTitle = "Cancel"
    let saveTitle = "Save"
    let okTitle = "OK"
    let accessTitle = "Access"
    let accessFooter = "Changes only what this device shows. Purchases and the server stay as they are."
    let peopleTitle = "People"
    let nobodyTitle = "Nobody yet"
    let accessOptions: [PremiumTier?] = [nil, .free, .premium, .ultra]
    let peopleOptions = [false, true]
    
    private let client: AIClient
    private let factory = OwnerItemFactory()
    private let purchases = PurchaseManager.shared
    private let haptics = HapticsManager.shared
    private let updateErrorTitle = "Couldn't Update"
    private let saveErrorTitle = "Couldn't Save"
    private let maxBalance: Decimal = 100_000
    private let maxAbsence: TimeInterval = 300
    
    init(client: AIClient) {
        self.client = client
    }
    
    // MARK: - Access
    
    func unlock() async {
        guard canUnlock else { return }
        
        acceptedPassword = password
        password = ""
        message = nil
        isChecking = true
        defer { isChecking = false }
        
        guard await load() != nil else { return }
        haptics.play(.success)
    }
    
    func lock() {
        reset()
        haptics.play(.success)
    }
    
    func reset() {
        generation += 1
        acceptedPassword = ""
        password = ""
        report = nil
        message = nil
        errorMessage = nil
        isEnteringBalance = false
    }
    
    func sceneChanged(isBackground: Bool) {
        guard !isBackground else {
            leftAt = AppDependencies.now
            return
        }
        
        if let leftAt, AppDependencies.now.timeIntervalSince(leftAt) > maxAbsence {
            reset()
        }
        leftAt = nil
    }
    
    // MARK: - Report
    
    func refresh() async {
        guard !isSaving else { return }
        await load()
    }
    
    func enterBalance() {
        balance = AmountInput(nil)
        isEnteringBalance = true
    }
    
    func saveBalance() async {
        guard canSaveBalance, !isSaving else { return }
        
        isSaving = true
        defer { isSaving = false }
        
        guard let answer = await load(balance: balance.value) else { return }
        
        if let problem = answer.openAI.problem {
            showError(factory.message(of: problem), title: saveErrorTitle)
        } else {
            haptics.play(.success)
        }
    }
    
    // MARK: - Labels
    
    func accessLabel(_ tier: PremiumTier?) -> String {
        switch tier {
        case nil: "Store"
        case .free: "Free"
        case .premium: "Premium"
        case .ultra: "Ultra"
        }
    }
    
    func peopleLabel(_ isSubscribedOnly: Bool) -> String {
        isSubscribedOnly ? subscribedTitle : "All"
    }
    
    // MARK: - Requests
    
    @discardableResult
    private func load(balance: Decimal? = nil) async -> OwnerReport? {
        generation += 1
        let generation = generation
        
        do throws(AIFailure) {
            let body = try AIClient.encode(OwnerRequest(password: acceptedPassword, balanceUSD: balance))
            let answer = try await client.send(body, policy: .quota, as: OwnerReport.self).result
            guard self.generation == generation else { return nil }
            report = factory.item(for: answer)
            return answer
        } catch {
            guard self.generation == generation, error.code != .cancelled || report == nil else { return nil }
            fail(error, title: balance == nil ? updateErrorTitle : saveErrorTitle)
            return nil
        }
    }
    
    private func fail(_ failure: AIFailure, title: String) {
        let text = factory.message(of: failure)
        let isRefused = failure.code == .denied || failure.code == .attempts
        
        guard report != nil, !isRefused else {
            let typed = isRefused ? "" : acceptedPassword
            reset()
            password = typed
            message = text
            return
        }
        showError(text, title: title)
    }
    
    private func showError(_ text: String, title: String) {
        errorTitle = title
        errorMessage = text
        haptics.play(.error)
    }
}
