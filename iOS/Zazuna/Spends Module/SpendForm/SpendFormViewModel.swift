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
    private struct Scanned {
        var amountText: String?
        var currencyCode: String?
        var day: Date?
        var categoryID: UUID?
        var note: String?
    }
    
    var spend: Spend
    var amount: AmountInput
    var split: GoalSplitDraft
    var isShowingCategories = false
    var isEveryTime = false
    var currencyOptions: [String] = []
    var dateOptions: [Date] = []
    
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
        choices.hint(free: hasAmount ? splitFree : nil, draft: split, reserved: lockedSplit, code: spend.currencyCode)
    }
    
    var splitTexts: [String] {
        split.texts
    }
    
    var isEveryTimeShown: Bool {
        planStore.plan(id: spend.planID) != nil && split.hasChanges
    }
    
    var everyTimeTitle: String {
        String(format: L10n("Goals.split.everyTime"), planStore.plan(id: spend.planID)?.name ?? "")
    }
    
    var categories: [PaymentCategory] {
        recency.ordered(categoryStore.categories(of: categoryKind))
    }
    
    var hints: AIMarkHints {
        AIMarkHints(marks: scanMarks)
    }
    
    var amountHint: String? {
        receiptHint ?? hints.amount
    }
    
    var isScanShown: Bool {
        scanner?.isShown == true
    }
    
    var isScanResultShown: Bool {
        guard let scanner, scanner.isShown, !scanner.isReading else { return false }
        return scanner.photo?.thumbnail != nil || scanner.isRefund || !currencyOptions.isEmpty || !dateOptions.isEmpty
    }
    
    var isCurrencyEnabled: Bool {
        guard let scanner else { return true }
        return !scanner.isReading && !scanner.isPreparing
    }
    
    var latestDate: Date {
        Calendar.zazuna.startOfDay(for: AppDependencies.now)
    }
    
    var deleteTitle: String {
        kind.deleteTitle
    }
    
    private(set) var scanner: ReceiptScanViewModel?
    
    private var scanMarks: Set<AIField> = []
    private var scanned = Scanned()
    
    private var receiptHint: String? {
        guard let plan = planStore.plan(id: spend.planID),
              let planDay = spend.planDay,
              let day = Calendar.zazuna.date(fromDay: planDay) else { return nil }
        return String(format: L10n("Income.receipt.hint"), plan.name, Formatters.current.incomeDates.dayText(day))
    }
    
    private var splitFree: Decimal {
        (amount.value ?? 0) - split.allocated - lockedSplit
    }
    
    private var hasAmount: Bool {
        (amount.value ?? 0) > 0
    }
    
    private var editedSpend: Spend {
        editor.edited(spend, amount: amount.value, from: initialSpend) { totals.snapshot(of: $0) }
    }
    
    let actions = SpendActions()
    let titles = CommonTitles()
    let isNew: Bool
    
    private let initialSpend: Spend
    private let lockedSplit: Decimal
    private let recency: CategoryRecency
    private let store: SpendStore
    private let planStore = IncomePlanStore.shared
    private let categoryStore = CategoryStore.shared
    private let haptics = HapticsManager.shared
    private let factory = SpendItemFactory()
    private let totals = MonthTotals()
    private let editor = SpendEditor()
    private let choices = GoalSplitChoices()
    private let currencies = CurrencyManager.shared
    private let router = AppRouter.shared
    
    init(spend: Spend, original: Spend? = nil, marks: Set<AIField> = [], allowsScan: Bool = true, isPrefilled: Bool = false) {
        let store = SpendStore.store(for: spend.kind)
        let isNew = store.spend(id: spend.id) == nil
        let choices = GoalSplitChoices()
        let rule = IncomePlanStore.shared.plan(id: spend.planID)?.goalSplits ?? [:]
        let isIncome = spend.kind == .income
        
        self.spend = spend
        self.store = store
        self.isNew = isNew
        var blank = spend
        if isPrefilled {
            blank.amount = 0
            blank.note = ""
            blank.categoryID = nil
        }
        initialSpend = original ?? blank
        amount = AmountInput(spend.amount > 0 ? spend.amount : nil)
        split = GoalSplitDraft(!isIncome ? [] : isNew ? choices.ruleShares(rule, amount: spend.amount, code: spend.currencyCode) : choices.shares(ofIncome: spend.id))
        lockedSplit = isIncome && !isNew ? choices.lockedAmount(ofIncome: spend.id) : 0
        recency = CategoryRecency(uses: store.recentSpends().map { ($0.categoryID, $0.day) })
        scanMarks = marks
        
        if isNew, allowsScan, spend.kind == .spending {
            scanner = ReceiptScanViewModel { [weak self] scan, categories in
                self?.applyScan(scan, categories: categories)
            }
        }
    }
    
    // MARK: - Editing
    
    func selectionChanged() {
        haptics.play(.selection)
    }
    
    func selectGoal(_ goal: Goal) {
        split.toggle(goal.id)
        rebalanceSplit()
        haptics.play(.selection)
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
    
    func requestDelete() {
        actions.requestDelete(factory.item(for: initialSpend))
    }
    
    func save() -> Bool {
        guard canSave else { return false }
        guard isIncome else { return actions.save(editedSpend) }
        let rule = planStore.plan(id: spend.planID).map { choices.rule(split, keeping: $0.goalSplits) }
        return actions.save(income: editedSpend, shares: split.shares, rule: isEveryTime && isEveryTimeShown ? rule : nil)
    }
    
    // MARK: - Receipt scan
    
    func chooseCurrency(_ code: String) {
        spend.currencyCode = code
        amount.sanitize(for: code)
        currencyOptions = []
        scanMarks.remove(.currency)
        haptics.play(.selection)
    }
    
    func chooseDate(_ day: Date) {
        spend.day = min(day, latestDate)
        dateOptions = []
        scanMarks.remove(.date)
        haptics.play(.selection)
    }
    
    func currencyChanged() {
        guard spend.currencyCode != scanned.currencyCode else { return }
        currencyOptions = []
        scanMarks.remove(.currency)
    }
    
    func moveToIncome() {
        var income = Spend(kind: .income, amount: amount.value ?? 0, currencyCode: spend.currencyCode, day: spend.day, note: spend.note)
        income.categoryID = categoryStore.category(for: .refunds)?.id
        router.prefilledSpendID = income.id
        router.spendForm = income
    }
    
    private func applyScan(_ scan: ReceiptScan, categories: [Int: UUID]) {
        let state = ReceiptFormState(
            isAmountTouched: amount.hasChanges && amount.text != scanned.amountText,
            isCurrencyTouched: spend.currencyCode != initialSpend.currencyCode && spend.currencyCode != scanned.currencyCode,
            isDayTouched: spend.day != initialSpend.day && spend.day != scanned.day,
            isCategoryTouched: spend.categoryID != initialSpend.categoryID && spend.categoryID != scanned.categoryID,
            isNoteTouched: spend.note != initialSpend.note && spend.note != scanned.note
        )
        let filler = ReceiptFiller(knownCodes: Set(currencies.codes), calendar: .zazuna)
        let fill = filler.fill(scan, state: state, categories: categories, today: AppDependencies.now)
        
        if let code = fill.currencyCode {
            spend.currencyCode = code
            scanned.currencyCode = code
        }
        if let value = fill.amount {
            amount.fill(value)
            amount.sanitize(for: spend.currencyCode)
            scanned.amountText = amount.text
        }
        if let day = fill.day {
            spend.day = min(day, latestDate)
            scanned.day = spend.day
        }
        if let id = fill.categoryID {
            spend.categoryID = id
            scanned.categoryID = id
        }
        if let note = fill.note {
            spend.note = String(note.prefix(Metrics.nameLimit))
            scanned.note = spend.note
        }
        
        let considered: [(AIField, Bool)] = [
            (.amount, !state.isAmountTouched),
            (.currency, !state.isCurrencyTouched),
            (.date, !state.isDayTouched),
            (.category, !state.isCategoryTouched)
        ]
        for (field, isConsidered) in considered where isConsidered {
            scanMarks.remove(field)
            if fill.marks.contains(field) {
                scanMarks.insert(field)
            }
        }
        if !state.isCurrencyTouched {
            currencyOptions = fill.currencyOptions
        }
        if !state.isDayTouched {
            dateOptions = fill.dateOptions
        }
        haptics.play(.success)
    }
}
