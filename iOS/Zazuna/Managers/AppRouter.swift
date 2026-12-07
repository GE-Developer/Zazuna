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
    var entryForm: AssetEntry?
    var incomePlanForm: IncomePlan?
    var goalForm: Goal?
    var goalMoveForm: GoalMove?
    var debtForm: Debt?
    var debtPaymentForm: DebtPayment?
    
    var segment: PaymentsSegment {
        didSet { defaults.set(segment.rawValue, forKey: segmentKey) }
    }
    
    var incomeSegment: IncomeSegment {
        didSet { defaults.set(incomeSegment.rawValue, forKey: incomeSegmentKey) }
    }
    
    var assetsSegment: AssetsSegment {
        didSet { defaults.set(assetsSegment.rawValue, forKey: assetsSegmentKey) }
    }
    
    var isShowingSheet: Bool {
        catalogKind != nil || isShowingSettings || assetForm != nil || spendForm != nil || entryForm != nil
            || incomePlanForm != nil || goalForm != nil || goalMoveForm != nil || debtForm != nil || debtPaymentForm != nil
            || paywall != nil || presentedSheets > 0
    }
    
    var ledgerAsset: Asset? {
        guard selectedTab == .assets, let id = openedLedgers.last else { return nil }
        return assetStore.asset(id: id)
    }
    
    private(set) var presentedSheets = 0
    private(set) var isSessionActive = false
    private(set) var dismissCount = 0
    
    private var lastPaywall: PaywallReason?
    private var openedLedgers: [UUID] = []
    private var goalToRestore: Goal?
    private var pendingLink: DeepLink?
    private var isHoldingLinks = false
    private var unsavedForms: Set<UUID> = []
    private var sheetsClosed: [@MainActor () -> Void] = []
    
    static let shared = AppRouter()
    
    private let store = PaymentStore.shared
    private let assetStore = AssetStore.shared
    private let goalStore = GoalStore.shared
    private let debtStore = DebtStore.shared
    private let entryStore = AssetEntryStore.shared
    private let ledger = AssetLedgerCalculator()
    private let purchases = PurchaseManager.shared
    private let currency = CurrencyManager.shared
    private let defaults = UserDefaults.standard
    private let segmentKey = AppStorageKey.paymentsSegment.key
    private let incomeSegmentKey = AppStorageKey.incomeSegment.key
    private let assetsSegmentKey = AppStorageKey.assetsSegment.key
    
    private init() {
        segment = PaymentsSegment(rawValue: defaults.string(forKey: segmentKey) ?? "") ?? .subscriptions
        incomeSegment = IncomeSegment(rawValue: defaults.string(forKey: incomeSegmentKey) ?? "") ?? .recurring
        assetsSegment = AssetsSegment(rawValue: defaults.string(forKey: assetsSegmentKey) ?? "") ?? .assets
    }
    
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
            selectedTab = .home
            self.segment = segment
            add(segment)
        case .income:
            selectedTab = .income
            incomeSegment = .oneTime
            addRecord(.income)
        }
    }
    
    func addEntry(_ kind: AssetEntryKind, to asset: Asset) {
        guard !isShowingSheet, assetStore.asset(id: asset.id) != nil else { return }
        
        entryForm = ledger.draft(
            for: asset,
            kind: kind,
            entries: entryStore.entries(of: asset.id),
            today: .now
        )
    }
    
    func ledgerAppeared(_ id: UUID) {
        openedLedgers.append(id)
    }
    
    func ledgerDisappeared(_ id: UUID) {
        guard let index = openedLedgers.lastIndex(of: id) else { return }
        openedLedgers.remove(at: index)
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
        
        if goalStore.canAdd(isPremium: purchases.isPremium) {
            goalForm = Goal(currencyCode: currency.entryCode)
        } else {
            paywall = .goalLimit
        }
    }
    
    func restoreAfterPaywall(_ goal: Goal) {
        goalToRestore = goal
        paywall = .goalLimit
    }
    
    func editGoal(_ goal: Goal) {
        guard !isShowingSheet else { return }
        goalForm = goal
    }
    
    func addMove(_ kind: GoalMoveKind, to goal: Goal) {
        guard !isShowingSheet, goalStore.goal(id: goal.id) != nil else { return }
        goalMoveForm = GoalMove(goalID: goal.id, kind: kind, currencyCode: goal.currencyCode)
    }
    
    func editMove(_ move: GoalMove) {
        guard !isShowingSheet else { return }
        goalMoveForm = move
    }
    
    func addDebt() {
        if debtStore.canAdd(isPremium: purchases.isPremium) {
            debtForm = Debt(currencyCode: currency.entryCode)
        } else {
            paywall = .debtLimit
        }
    }
    
    func editDebt(_ debt: Debt) {
        guard !isShowingSheet else { return }
        debtForm = debt
    }
    
    func addRepayment(to debt: Debt) {
        guard !isShowingSheet, debtStore.debt(id: debt.id) != nil else { return }
        debtPaymentForm = DebtPayment(debtID: debt.id, currencyCode: debt.currencyCode)
    }
    
    func editRepayment(_ payment: DebtPayment) {
        guard !isShowingSheet else { return }
        debtPaymentForm = payment
    }
    
    func addAsset() {
        let canAdd = PremiumRules.canAddAsset(to: assetStore.assets.count, isPremium: purchases.isPremium)
        
        if canAdd {
            assetForm = Asset(currencyCode: currency.entryCode)
        } else {
            paywall = .assetLimit
        }
    }
    
    func addPayment(_ kind: PaymentKind) {
        let canAdd = PremiumRules.canAddPayment(to: store.payments.count, isPremium: purchases.isPremium)
        
        if canAdd {
            catalogKind = kind
        } else {
            paywall = .limit
        }
    }
    
    func sheetAppeared() {
        presentedSheets += 1
    }
    
    func onSheetsClosed(_ handler: @escaping @MainActor () -> Void) {
        sheetsClosed.append(handler)
    }
    
    func sheetDisappeared() {
        presentedSheets = max(presentedSheets - 1, 0)
        
        if presentedSheets == 0 {
            sheetsClosed.forEach { $0() }
        }
        
        guard presentedSheets == 0, !isHoldingLinks, let link = pendingLink else { return }
        pendingLink = nil
        show(link)
    }
    
    func setUnsavedChanges(_ hasChanges: Bool, id: UUID) {
        if hasChanges {
            unsavedForms.insert(id)
        } else {
            unsavedForms.remove(id)
        }
    }
    
    func continueAdding() {
        guard purchases.isPremium, paymentToOpen == nil, pendingLink == nil else { return }
        
        switch lastPaywall {
        case .limit: addPayment(segment.paymentKind ?? .subscription)
        case .assetLimit: addAsset()
        case .goalLimit:
            if let goal = goalToRestore {
                restore(goal)
            } else {
                addGoal()
            }
        case .debtLimit: addDebt()
        case .quickSpend: addSpend()
        default: break
        }
    }
    
    func unlock() {
        paywall = .locked
    }
    
    func open(_ url: URL) {
        DeepLink(url).map(open)
    }
    
    func open(_ link: DeepLink) {
        guard isSessionActive, !isHoldingLinks else {
            pendingLink = link
            return
        }
        guard unsavedForms.isEmpty, link != .spend || spendForm?.kind != .spending else { return }
        guard presentedSheets > 0 else { return show(link) }
        
        pendingLink = link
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
    
    private func restore(_ goal: Goal) {
        var goal = goalStore.goal(id: goal.id) ?? goal
        goal.completedAt = nil
        goalToRestore = nil
        try? goalStore.save(goal)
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
        selectedTab = .home
        store.payment(id: id).map { segment = PaymentsSegment($0.kind) }
        paymentToOpen = id
    }
    
    private func openPayments() {
        closeSheets()
        selectedTab = .home
        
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
        selectedTab = .home
        segment = .spends
        isOpeningSpends = true
    }
    
    func startSession() {
        presentedSheets = 0
        unsavedForms = []
        openedLedgers = []
        goalToRestore = nil
        lastPaywall = nil
        isSessionActive = true
        
        guard !isHoldingLinks, let link = pendingLink else { return }
        pendingLink = nil
        show(link)
    }
    
    func reset() {
        isSessionActive = false
        closeSheets()
        pendingLink = nil
        paymentToOpen = nil
        isOpeningSpends = false
        selectedTab = .trends
    }
    
    private func closeSheets() {
        catalogKind = nil
        isShowingSettings = false
        assetForm = nil
        spendForm = nil
        entryForm = nil
        incomePlanForm = nil
        goalForm = nil
        goalMoveForm = nil
        debtForm = nil
        debtPaymentForm = nil
        paywall = nil
        dismissCount += 1
    }
}
