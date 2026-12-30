//
//  AIRunner.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AIRunner<Payload: Decodable & Sendable> {
    private struct Pending {
        let request: AIRequest?
        let body: Data
    }
    
    @ObservationIgnored var onResult: ((Payload) -> Void)?
    @ObservationIgnored var onFailure: ((AIFailure) -> Void)?
    @ObservationIgnored private(set) var answeredCallID: String?
    
    var alert: AIAlert?
    var paywall: PaywallReason?
    
    var availability: AIAvailability {
        ai.availability(for: task.rawValue)
    }
    
    var isShown: Bool {
        availability != .hidden
    }
    
    var isPaywalled: Bool {
        availability == .paywall
    }
    
    var footer: String? {
        text.footer(availability, now: AppDependencies.now)
    }
    
    var readingTitle: String {
        isStillReading ? L10n("AI.stillReading") : task.readingTitle
    }
    
    var storeURL: URL? {
        AppLink.appStore.url
    }
    
    private(set) var isReading = false
    private(set) var isStillReading = false
    
    private var work: Task<Void, Never>?
    private var stillTask: Task<Void, Never>?
    private var pending: Pending?
    private var lastFailure: AIFailureCode?
    private var isPlanRechecked = false
    private var run = UUID()
    
    private var text: AIStatusText {
        AIStatusText(locale: languages.locale, task: task)
    }
    
    let task: AITask
    let consent = AIConsentViewModel()
    let cancelTitle = L10n("Payments.Action.cancel")
    let okTitle = L10n("Payments.Action.ok")
    let retryTitle = L10n("Paywall.retry")
    let settingsTitle = L10n("PaymentForm.Notifications.openSettings")
    let ultraTitle = L10n("AI.getUltra")
    let updateTitle = L10n("Sync.Update.action")
    let laterTitle = L10n("Sync.Update.later")
    
    private let ai = AIManager.shared
    private let network = NetworkMonitor.shared
    private let purchases = PurchaseManager.shared
    private let languages = LanguageManager.shared
    private let stillAfter: Duration = .seconds(15)
    
    private let policy: AIRetryPolicy
    private let presentsAlerts: Bool
    
    init(task: AITask, policy: AIRetryPolicy = .task, presentsAlerts: Bool = true) {
        self.task = task
        self.policy = policy
        self.presentsAlerts = presentsAlerts
        ai.refreshQuota()
    }
    
    func openPaywall() {
        paywall = task == .importProbe || task == .importPart ? .imports : .ai
    }
    
    func openUltra() {
        paywall = .ultra
    }
    
    func canStart(afterConsent start: @escaping @MainActor () -> Void) -> Bool {
        guard !isReading else { return false }
        
        switch availability {
        case .hidden:
            return false
        case .paywall:
            openPaywall()
            return false
        case .ready, .needsConsent:
            guard network.isConnected else {
                alert = AIAlert(title: task.failedTitle, message: L10n("Paywall.error.network"), action: .none)
                return false
            }
            guard availability != .needsConsent else {
                consent.ask(then: start)
                return false
            }
            return true
        case .updateRequired:
            present(AIFailure(.updateRequired))
        case .unavailable:
            present(AIFailure(.aiUnavailable))
        case .resting(let date):
            present(AIFailure(.budget, moneyResetsAt: date))
        case .exhausted(let usage, let plan):
            present(AIFailure(.limit, resetsAt: usage.resetsAt, plan: plan))
        }
        return false
    }
    
    func start(_ operation: @escaping @MainActor (UUID) async -> Void) {
        isPlanRechecked = false
        let run = beginReading()
        work = Task { await operation(run) }
    }
    
    func isCurrent(_ run: UUID) -> Bool {
        self.run == run && !Task.isCancelled
    }
    
    func send(_ request: AIRequest, run: UUID) async {
        guard isCurrent(run) else { return }
        let body = await encoded(request)
        guard isCurrent(run) else { return }
        guard let body else {
            finish()
            fail(AIFailure(.badRequest))
            return
        }
        pending = Pending(request: request, body: body)
        await deliver(body, run: run)
    }
    
    func send(body: Data, run: UUID) async {
        guard isCurrent(run) else { return }
        pending = Pending(request: nil, body: body)
        await deliver(body, run: run)
    }
    
    func retry() {
        guard let pending, !isReading else { return }
        let run = beginReading()
        
        if let request = pending.request, lastFailure?.needsNewCallID == true {
            let fresh = request.withNewCallID()
            work = Task { await send(fresh, run: run) }
        } else {
            let body = pending.body
            work = Task { await deliver(body, run: run) }
        }
    }
    
    func cancel() {
        work?.cancel()
        finish()
        ai.refreshQuota(force: true)
    }
    
    func finish() {
        run = UUID()
        isReading = false
        isStillReading = false
        stillTask?.cancel()
        stillTask = nil
    }
    
    // MARK: - Sending
    
    private func encoded(_ request: AIRequest) async -> Data? {
        try? await OffMain.run { try AIClient.encode(request) }
    }
    
    private func deliver(_ body: Data, run: UUID) async {
        do {
            let envelope = try await ai.send(body, as: Payload.self, policy: policy)
            guard self.run == run, !Task.isCancelled else { return }
            finish()
            answeredCallID = envelope.callID ?? pending?.request?.callID
            pending = nil
            lastFailure = nil
            onResult?(envelope.result)
        } catch {
            guard self.run == run else { return }
            finish()
            guard error.code != .cancelled else {
                onFailure?(error)
                return
            }
            lastFailure = error.code
            ai.refreshQuota(force: true)
            if error.code == .noPlan, purchases.isPremium, !isPlanRechecked {
                recheckPlan()
                return
            }
            fail(error)
        }
    }
    
    private func recheckPlan() {
        guard let pending else { return }
        isPlanRechecked = true
        let run = beginReading()
        work = Task {
            await ai.refreshPlan()
            guard self.run == run, !Task.isCancelled else { return }
            guard purchases.isPremium else {
                finish()
                fail(AIFailure(.noPlan))
                return
            }
            await deliver(pending.body, run: run)
        }
    }
    
    private func beginReading() -> UUID {
        let run = UUID()
        self.run = run
        isReading = true
        isStillReading = false
        stillTask?.cancel()
        let delay = stillAfter
        stillTask = Task {
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, self.run == run, isReading else { return }
            isStillReading = true
        }
        return run
    }
    
    // MARK: - Alerts
    
    private func fail(_ failure: AIFailure) {
        if presentsAlerts {
            show(failure)
        }
        onFailure?(failure)
    }
    
    private func show(_ failure: AIFailure) {
        guard failure.code != .consentRequired else {
            consent.ask { [weak self] in self?.retry() }
            return
        }
        guard failure.code != .noPlan || purchases.isPremium else {
            openPaywall()
            return
        }
        present(failure)
    }
    
    private func present(_ failure: AIFailure) {
        let line = text.failure(failure, canPurchase: purchases.canPurchase)
        alert = AIAlert(title: line.title, message: line.message, action: line.action, feedback: line.feedback)
    }
}
