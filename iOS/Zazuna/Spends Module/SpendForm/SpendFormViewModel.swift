//
//  SpendFormViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class SpendFormViewModel {
    var spend: Spend
    var amount: AmountInput
    var split: GoalSplitDraft
    var isShowingCategories = false
    var isEveryTime = false
    
    var title: String {
        isNew ? kind.newTitle : kind.editTitle
    }
    
    var kind: JournalKind {
        spend.kind
    }
    
    var categoryKind: CategoryKind {
        kind.categoryKind
    }
    
    var isIncome: Bool {
        kind == .income
    }
    
    var hasChanges: Bool {
        spend != initialSpend || amount.hasChanges || split.hasChanges
    }
    
    var isDeleted: Bool {
        !isNew && store.spend(id: spend.id) == nil
    }
    
    var canSave: Bool {
        (amount.value ?? 0) > 0 && !isSplitOver
    }
    
    var splitGoals: [Goal] {
        isIncome ? choices.goals(keeping: split) : []
    }
    
    var isSplitShown: Bool {
        isIncome && (!splitGoals.isEmpty || lockedSplit > 0)
    }
    
    var isSplitOver: Bool {
        isIncome && hasAmount && splitFree < 0
    }
    
    var splitHint: String? {
        choices.hint(free: hasAmount ? splitFree : nil, draft: split, reserved: lockedSplit, code: spend.currencyCode, fallback: nil)
    }
    
    var splitTexts: [String] {
        split.texts
    }
    
    var isEveryTimeShown: Bool {
        planStore.plan(id: spend.planID) != nil && split.hasChanges
    }
    
    var splitTitle: String {
        L10n("Goals.split")
    }
    
    var everyTimeTitle: String {
        String(format: L10n("Goals.split.everyTime"), planStore.plan(id: spend.planID)?.name ?? "")
    }
    
    var categories: [PaymentCategory] {
        categoryStore.categories(of: categoryKind)
    }
    
    var previewItem: SpendItem {
        factory.item(for: editedSpend, setAside: isIncome ? split.allocated : nil)
    }
    
    var similarHint: String? {
        guard isNew, kind == .spending, canSave else { return nil }
        
        let payments = paymentStore.payments.filter { !$0.isArchived }
        return finder.payment(similarTo: editedSpend, in: payments).map {
            let key: String.LocalizationValue = $0.kind == .expense ? "Spends.similar.expense" : "Spends.similar.subscription"
            return String(format: L10n(key), $0.name)
        }
    }
    
    var receiptHint: String? {
        guard let plan = planStore.plan(id: spend.planID), let day = spend.planDay.flatMap(Calendar.zazuna.date(fromDay:)) else { return nil }
        return String(format: L10n("Income.receipt.hint"), plan.name, Formatters.current.incomeDates.dayText(day))
    }
    
    var latestDate: Date {
        Calendar.zazuna.startOfDay(for: .now)
    }
    
    var deleteTitle: String {
        kind.deleteTitle
    }
    
    private var splitFree: Decimal {
        (amount.value ?? 0) - split.allocated - lockedSplit
    }
    
    private var hasAmount: Bool {
        (amount.value ?? 0) > 0
    }
    
    private var editedSpend: Spend {
        var edited = spend
        edited.note = spend.note.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.amount = amount.value ?? 0
        edited.day = Calendar.zazuna.startOfDay(for: spend.day)
        
        let isRepriced = edited.amount != initialSpend.amount
            || edited.currencyCode != initialSpend.currencyCode
            || edited.baseCode == nil
        
        return isRepriced ? totals.snapshot(of: edited) : edited
    }
    
    let actions = SpendActions()
    let titles = FormTitles()
    let isNew: Bool
    
    private let initialSpend: Spend
    private let lockedSplit: Decimal
    private let store: SpendStore
    private let planStore = IncomePlanStore.shared
    private let paymentStore = PaymentStore.shared
    private let categoryStore = CategoryStore.shared
    private let haptics = HapticsManager.shared
    private let factory = SpendItemFactory()
    private let finder = SimilarPaymentFinder()
    private let totals = MonthTotals()
    private let choices = GoalSplitChoices()
    
    init(spend: Spend) {
        let store = SpendStore.store(for: spend.kind)
        let isNew = store.spend(id: spend.id) == nil
        let choices = GoalSplitChoices()
        let rule = IncomePlanStore.shared.plan(id: spend.planID)?.goalSplits ?? [:]
        let isIncome = spend.kind == .income
        
        self.spend = spend
        self.store = store
        self.isNew = isNew
        initialSpend = spend
        amount = AmountInput(spend.amount > 0 ? spend.amount : nil)
        split = GoalSplitDraft(!isIncome ? [] : isNew ? choices.ruleShares(rule, amount: spend.amount, code: spend.currencyCode) : choices.shares(ofIncome: spend.id))
        lockedSplit = isIncome && !isNew ? choices.lockedAmount(ofIncome: spend.id) : 0
    }
    
    func selectionChanged() {
        haptics.selectionChanged()
    }
    
    func requestDelete() {
        actions.requestDelete(factory.item(for: initialSpend))
    }
    
    func selectGoal(_ goal: Goal) {
        split.toggle(goal.id)
        rebalanceSplit()
        haptics.selectionChanged()
    }
    
    func rebalanceSplit() {
        guard isIncome else { return }
        
        if isNew, let rule = planStore.plan(id: spend.planID)?.goalSplits, !rule.isEmpty, !split.hasChanges {
            split.reset(to: choices.ruleShares(rule, amount: amount.value, code: spend.currencyCode))
            return
        }
        
        let goals = splitGoals
        split.rebalance(total: amount.value ?? 0, reserved: lockedSplit, code: spend.currencyCode) { id, free in
            goals.first { $0.id == id }.map { choices.suggestion(for: $0, free: free, code: spend.currencyCode) } ?? free
        }
    }
    
    func save() -> Bool {
        guard canSave else { return false }
        guard isIncome else { return actions.save(editedSpend) }
        let rule = planStore.plan(id: spend.planID).map { choices.rule(split, keeping: $0.goalSplits) }
        return actions.save(income: editedSpend, shares: split.shares, rule: isEveryTime && isEveryTimeShown ? rule : nil)
    }
}
