//
//  AppRouter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AppRouter {
    var selectedTab = RootTab.trends
    var catalogKind: PaymentKind?
    var isShowingSettings = false
    
    var paywall: PaywallReason? {
        didSet { lastPaywall = oldValue ?? lastPaywall }
    }
    
    var paymentToOpen: UUID?
    var isOpeningSpends = false
    var assetForm: Asset?
    var spendForm: Spend?
    var prefilledSpendID: UUID?
    var entryForm: AssetEntry?
    var incomePlanForm: IncomePlan?
    var goalForm: Goal?
    var goalMoveForm: GoalMove?
    var debtForm: Debt?
    var debtPaymentForm: DebtPayment?
    var balanceForm: BalanceDraft?
    var assistant: AssistantEntry?
    
    var segment: PaymentsSegment {
        didSet { defaults.set(segment.rawValue, forKey: segmentKey) }
    }
    
    var incomeSegment: IncomeSegment {
        didSet { defaults.set(incomeSegment.rawValue, forKey: incomeSegmentKey) }
    }
    
    var assetsSegment: AssetsSegment {
        didSet { defaults.set(assetsSegment.rawValue, forKey: assetsSegmentKey) }
    }
    
    var isShowingAssistant: Bool {
        assistant != nil
    }
    
    var isShowingSheet: Bool {
        catalogKind != nil || isShowingSettings || assetForm != nil || spendForm != nil || entryForm != nil
            || incomePlanForm != nil || goalForm != nil || goalMoveForm != nil || debtForm != nil || debtPaymentForm != nil
            || balanceForm != nil || paywall != nil || presentedSheets > 0
    }
    
    var ledgerAsset: Asset? {
        guard selectedTab == .assets, let id = openedLedgers.last else { return nil }
        return assetStore.asset(id: id)
    }
    
    private(set) var presentedSheets = 0
    private(set) var isSessionActive = false
    private(set) var isAssistantOnScreen = false
    private(set) var dismissCount = 0
    private(set) var settingsPage: SettingsPage?
    
    private var lastPaywall: PaywallReason?
    private var pendingAssistant: AssistantEntry?
    private var openedLedgers: [UUID] = []
    private var goalToRestore: Goal?
    private var pendingLink: DeepLink?
    private var isHoldingLinks = false
    private var unsavedForms: Set<UUID> = []
    private var sheetsClosed: [@MainActor () -> Void] = []
    
    private let store: PaymentStore
    private let assetStore: AssetStore
    private let goalStore: GoalStore
    private let debtStore: DebtStore
    private let entryStore: AssetEntryStore
    private let ledger = AssetLedgerCalculator()
    private let purchases: PurchaseManager
    private let currency: CurrencyManager
    private let defaults: UserDefaults
    private let segmentKey = AppStorageKey.paymentsSegment.key
    private let incomeSegmentKey = AppStorageKey.incomeSegment.key
    private let assetsSegmentKey = AppStorageKey.assetsSegment.key
    
    init(
        payments: PaymentStore = .shared,
        assets: AssetStore = .shared,
        goals: GoalStore = .shared,
        debts: DebtStore = .shared,
        entries: AssetEntryStore = .shared,
        purchases: PurchaseManager = .shared,
        currency: CurrencyManager = .shared,
        defaults: UserDefaults = .standard
    ) {
        store = payments
        assetStore = assets
        goalStore = goals
        debtStore = debts
        entryStore = entries
        self.purchases = purchases
        self.currency = currency
        self.defaults = defaults
        segment = PaymentsSegment(rawValue: defaults.string(forKey: segmentKey) ?? "") ?? .subscriptions
        incomeSegment = IncomeSegment(rawValue: defaults.string(forKey: incomeSegmentKey) ?? "") ?? .recurring
        assetsSegment = AssetsSegment(rawValue: defaults.string(forKey: assetsSegmentKey) ?? "") ?? .assets
    }
}

// MARK: - Tabs
extension AppRouter {
    func select(_ tab: RootTab) {
        selectedTab = tab
        closeAssistant()
    }
}

// MARK: - Session
extension AppRouter {
    func startSession() {
        presentedSheets = 0
        unsavedForms = []
        openedLedgers = []
        goalToRestore = nil
        lastPaywall = nil
        pendingAssistant = nil
        isSessionActive = true
        openPendingLink()
    }
    
    func reset() {
        isSessionActive = false
        closeSheets()
        pendingLink = nil
        paymentToOpen = nil
        isOpeningSpends = false
        select(.trends)
    }
    
    private func closeSheets() {
        catalogKind = nil
        isShowingSettings = false
        settingsPage = nil
        assetForm = nil
        spendForm = nil
        entryForm = nil
        incomePlanForm = nil
        goalForm = nil
        goalMoveForm = nil
        debtForm = nil
        debtPaymentForm = nil
        balanceForm = nil
        paywall = nil
        dismissCount += 1
    }
}

// MARK: - Adding
extension AppRouter {
    func addItem() {
        guard isSessionActive, !isShowingSheet else { return }
        
        if let ledgerAsset {
            addEntry(.expense, to: ledgerAsset)
            return
        }
        
        switch selectedTab {
        case .trends: addSpend()
        case .home: add(segment)
        case .income: add(incomeSegment)
        case .assets: add(assetsSegment)
        }
    }
    
    func addSecondItem() {
        guard isSessionActive else { return }
        
        if let ledgerAsset {
            addEntry(.income, to: ledgerAsset)
        } else if selectedTab == .trends {
            addRecord(.income)
        } else {
            addSpend()
        }
    }
    
    func start(_ kind: CategoryKind) {
        switch kind {
        case .subscription, .expense, .spending:
            let segment = kind.paymentKind.map { PaymentsSegment($0) } ?? .spends
            select(.home)
            self.segment = segment
            add(segment)
        case .income:
            select(.income)
            incomeSegment = .oneTime
            addRecord(.income)
        }
    }
    
    func add(_ segment: PaymentsSegment) {
        if let kind = segment.paymentKind {
            addPayment(kind)
        } else {
            addSpend()
        }
    }
    
    func add(_ segment: IncomeSegment) {
        switch segment {
        case .recurring: addIncomePlan()
        case .oneTime: addRecord(.income)
        case .goals: addGoal()
        }
    }
    
    func add(_ segment: AssetsSegment) {
        switch segment {
        case .assets: addAsset()
        case .debts: addDebt()
        }
    }
    
    func addSpend() {
        addRecord(.spending)
    }
    
    func addRecord(_ kind: JournalKind) {
        guard !isShowingSheet else { return }
        
        spendForm = Spend(kind: kind, currencyCode: currency.entryCode)
    }
    
    func addIncomePlan() {
        guard !isShowingSheet else { return }
        
        incomePlanForm = IncomePlan(currencyCode: currency.entryCode)
    }
    
    func addGoal() {
        goalToRestore = nil
        
        if goalStore.canAdd {
            goalForm = Goal(currencyCode: currency.entryCode)
        } else {
            paywall = .goalLimit
        }
    }
    
    func addMove(_ kind: GoalMoveKind, to goal: Goal) {
        guard !isShowingSheet, goalStore.goal(id: goal.id) != nil else { return }
        goalMoveForm = GoalMove(goalID: goal.id, kind: kind, currencyCode: goal.currencyCode)
    }
    
    func addDebt() {
        if debtStore.canAdd {
            debtForm = Debt(currencyCode: currency.entryCode)
        } else {
            paywall = .debtLimit
        }
    }
    
    func addRepayment(to debt: Debt) {
        guard !isShowingSheet, debtStore.debt(id: debt.id) != nil else { return }
        debtPaymentForm = DebtPayment(debtID: debt.id, currencyCode: debt.currencyCode)
    }
    
    func addAsset() {
        if assetStore.canAdd {
            assetForm = Asset(currencyCode: currency.entryCode)
        } else {
            paywall = .assetLimit
        }
    }
    
    func addPayment(_ kind: PaymentKind) {
        if store.canAdd {
            catalogKind = kind
        } else {
            paywall = .limit
        }
    }
}

// MARK: - Editing
extension AppRouter {
    func editSpend(_ spend: Spend) {
        guard !isShowingSheet else { return }
        spendForm = spend
    }
    
    func editIncomePlan(_ plan: IncomePlan) {
        guard !isShowingSheet else { return }
        incomePlanForm = plan
    }
    
    func editGoal(_ goal: Goal) {
        guard !isShowingSheet else { return }
        goalForm = goal
    }
    
    func editMove(_ move: GoalMove) {
        guard !isShowingSheet else { return }
        goalMoveForm = move
    }
    
    func editDebt(_ debt: Debt) {
        guard !isShowingSheet else { return }
        debtForm = debt
    }
    
    func editRepayment(_ payment: DebtPayment) {
        guard !isShowingSheet else { return }
        debtPaymentForm = payment
    }
    
    func editAsset(_ asset: Asset) {
        guard !isShowingSheet else { return }
        assetForm = asset
    }
    
    func editEntry(_ entry: AssetEntry) {
        guard !isShowingSheet else { return }
        entryForm = entry
    }
    
    func openBalanceForm(_ draft: BalanceDraft) {
        guard !isShowingSheet else { return }
        balanceForm = draft
    }
}

// MARK: - Asset ledger
extension AppRouter {
    func addEntry(_ kind: AssetEntryKind, to asset: Asset) {
        guard !isShowingSheet, assetStore.asset(id: asset.id) != nil else { return }
        
        entryForm = ledger.draft(
            for: asset,
            kind: kind,
            entries: entryStore.entries(of: asset.id),
            today: AppDependencies.now
        )
    }
    
    func ledgerAppeared(_ id: UUID) {
        openedLedgers.append(id)
    }
    
    func ledgerDisappeared(_ id: UUID) {
        guard let index = openedLedgers.lastIndex(of: id) else { return }
        openedLedgers.remove(at: index)
    }
}

// MARK: - Assistant
extension AppRouter {
    func openAssistant(_ entry: AssistantEntry) {
        guard isSessionActive, !isShowingSheet else { return }
        
        if purchases.isPremium {
            assistant = entry
        } else {
            pendingAssistant = entry
            paywall = .ai
        }
    }
    
    func closeAssistant() {
        assistant = nil
    }
    
    func assistantAppeared() {
        isAssistantOnScreen = true
    }
    
    func assistantDisappeared() {
        isAssistantOnScreen = false
        openPendingLink()
    }
}

// MARK: - Settings
extension AppRouter {
    func openSettings(at page: SettingsPage?) {
        guard !isShowingSheet else { return }
        
        settingsPage = page
        isShowingSettings = true
    }
    
    func takeSettingsPage() -> SettingsPage? {
        guard let page = settingsPage else { return nil }
        settingsPage = nil
        return page
    }
}

// MARK: - Sheets
extension AppRouter {
    func sheetAppeared() {
        presentedSheets += 1
    }
    
    func onSheetsClosed(_ handler: @escaping @MainActor () -> Void) {
        sheetsClosed.append(handler)
    }
    
    func sheetDisappeared() {
        presentedSheets = max(presentedSheets - 1, 0)
        guard presentedSheets == 0 else { return }
        
        sheetsClosed.forEach { $0() }
        openPendingLink()
    }
    
    func setUnsavedChanges(_ hasChanges: Bool, id: UUID) {
        if hasChanges {
            unsavedForms.insert(id)
        } else {
            unsavedForms.remove(id)
        }
    }
}

// MARK: - Paywall
extension AppRouter {
    func continueAdding() {
        let requestedAssistant = pendingAssistant
        pendingAssistant = nil
        guard purchases.isPremium, paymentToOpen == nil, pendingLink == nil else { return }
        
        switch lastPaywall {
        case .limit: addPayment(segment.paymentKind ?? .subscription)
        case .assetLimit: addAsset()
        case .goalLimit:
            if let goal = goalToRestore {
                goalToRestore = nil
                GoalActions.restore(goal, in: goalStore)
            } else {
                addGoal()
            }
        case .debtLimit: addDebt()
        case .quickSpend: addSpend()
        case .ai:
            if let requestedAssistant {
                assistant = requestedAssistant
            }
        default: break
        }
    }
    
    func unlock() {
        paywall = .locked
    }
    
    func restoreAfterPaywall(_ goal: Goal) {
        goalToRestore = goal
        paywall = .goalLimit
    }
}

// MARK: - Links
extension AppRouter {
    func open(_ url: URL) {
        DeepLink(url).map { open($0) }
    }
    
    func open(_ link: DeepLink) {
        guard isSessionActive, !isHoldingLinks else {
            pendingLink = link
            return
        }
        guard link != .premium || !purchases.isPremium else { return }
        guard unsavedForms.isEmpty, link != .spend || spendForm?.kind != .spending else { return }
        
        pendingLink = link
        guard presentedSheets > 0 else { return openPendingLink() }
        closeSheets()
    }
    
    func holdLinks() {
        isHoldingLinks = true
    }
    
    func releaseLinks() {
        isHoldingLinks = false
        guard isSessionActive, let link = pendingLink else { return }
        pendingLink = nil
        open(link)
    }
    
    private func openPendingLink() {
        guard presentedSheets == 0, !isHoldingLinks, let link = pendingLink else { return }
        guard !isAssistantOnScreen else { return closeAssistant() }
        
        pendingLink = nil
        show(link)
    }
    
    private func show(_ link: DeepLink) {
        switch link {
        case .payment(let id): openPayment(id)
        case .payments: openPayments()
        case .premium: openPremium()
        case .spend: openSpend()
        case .spends: openSpends()
        }
    }
    
    private func openPayment(_ id: UUID) {
        closeSheets()
        select(.home)
        store.payment(id: id).map { segment = PaymentsSegment($0.kind) }
        paymentToOpen = id
    }
    
    private func openPayments() {
        closeSheets()
        select(.home)
        
        if segment == .spends {
            segment = .subscriptions
        }
    }
    
    private func openPremium() {
        guard !purchases.isPremium else { return }
        
        closeSheets()
        paywall = .widgets
    }
    
    private func openSpend() {
        openSpends()
        
        if purchases.isPremium {
            spendForm = Spend(currencyCode: currency.entryCode)
        } else {
            paywall = .quickSpend
        }
    }
    
    private func openSpends() {
        closeSheets()
        select(.home)
        segment = .spends
        isOpeningSpends = true
    }
}

// MARK: - Shared
extension AppRouter {
    static var shared: AppRouter {
        AppDependencies.scoped?.router ?? live
    }
    
    private static let live = AppRouter()
}
