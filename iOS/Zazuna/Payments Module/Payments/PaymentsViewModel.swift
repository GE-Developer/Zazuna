//
//  PaymentsViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class PaymentsViewModel {
    var isShowingCalculation = false
    var highlightedID: UUID?
    
    var segment: PaymentsSegment {
        get { router.segment }
        set { router.segment = newValue }
    }
    
    var sort: PaymentSort {
        get { sortSettings.sort }
        set { sortSettings.sort = newValue }
    }
    
    var isGrouped: Bool {
        get { sortSettings.isGrouped }
        set { sortSettings.isGrouped = newValue }
    }
    
    var kind: PaymentKind? {
        segment.paymentKind
    }
    
    var sections: [PaymentSection] {
        let sections = (isGroupedByCategory ? categorySections : [activeSection]) + [endedSection, pausedSection]
        return sections.filter { !$0.items.isEmpty }
    }
    
    var lockedItems: [PaymentItem] {
        guard !search.hasQuery, !isFocused else { return [] }
        return store.lockedPayments.filter { $0.kind == kind }.map { factory.item(for: $0, today: today) }
    }
    
    var shares: [CostShare] {
        group.shares
    }
    
    var lastAddedPayment: Payment? {
        store.lastAdded
    }
    
    var hasNoResults: Bool {
        search.hasQuery && sections.isEmpty
    }
    
    var otherResultsText: String? {
        guard hasNoResults, let otherKind else { return nil }
        
        let count = store.payments.filter { $0.kind == otherKind && search.matches($0.name, $0.purpose) }.count
        guard count > 0 else { return nil }
        
        return switch otherKind {
        case .subscription: L10n("\(count) Payments.Search.inSubscriptions")
        case .expense: L10n("\(count) Payments.Search.inBills")
        }
    }
    
    var pausedText: String? {
        let count = kindPayments.filter(\.isArchived).count
        return count > 0 ? L10n("\(count) Payments.paused") : nil
    }
    
    var firstPausedID: UUID? {
        sections.first { $0.id == sectionID(pausedSectionID) }?.items.first?.id
    }
    
    var hasPayments: Bool {
        !kindPayments.isEmpty
    }
    
    var hasSearch: Bool {
        kind == nil ? journal.hasSpends : hasPayments
    }
    
    var journalQuery: String {
        segment == .spends ? search.query : ""
    }
    
    var header: HeaderContent? {
        guard !search.isActive else { return nil }
        
        switch segment {
        case .subscriptions, .bills:
            guard hasPayments || hasLockedPayments else { return nil }
            
            let cost = shownCost
            return HeaderContent(
                title: costTitle,
                amount: money.strings(cost.amount, code: currency.baseCode),
                shares: shares,
                focus: focus,
                notes: cost.footerNotes
            )
        case .spends:
            return journal.hasSpends ? journal.header : nil
        }
    }
    
    var canReorder: Bool {
        !isGroupedByCategory && !search.hasQuery && !isFocused
    }
    
    var title: String {
        RootTab.home.title
    }
    
    var addTitle: String {
        segment.addTitle
    }
    
    var noResultsMessage: String {
        L10n("Payments.Search.empty")
    }
    
    var pausedTitle: String {
        L10n("Inactive.title")
    }
    
    var endedTitle: String {
        L10n("Payments.Section.ended")
    }
    
    var emptyTitle: String {
        kind?.emptyTitle ?? ""
    }
    
    var emptyMessage: String {
        kind?.emptyMessage ?? ""
    }
    
    var sortTitle: String {
        L10n("Payments.Menu.sort")
    }
    
    var groupTitle: String {
        L10n("Payments.Menu.group")
    }
    
    var costHint: String {
        L10n("Payments.Cost.hint")
    }
    
    var pausedHint: String {
        L10n("Payments.paused.hint")
    }
    
    private var today = AppDependencies.now
    
    private var costTitle: String {
        costSettings.activeMode.title(for: costSettings.period)
    }
    
    private var kindPayments: [Payment] {
        store.payments.filter { $0.kind == kind }
    }
    
    private var hasLockedPayments: Bool {
        store.lockedPayments.contains { $0.kind == kind }
    }
    
    private var activePayments: [Payment] {
        kindPayments.filter { !$0.isArchived }
    }
    
    private var otherKind: PaymentKind? {
        kind.flatMap { kind in PaymentKind.allCases.first { $0 != kind } }
    }
    
    private var isGroupedByCategory: Bool {
        isGrouped && activePayments.contains { categoryStore.category(of: $0) != nil }
    }
    
    private var currentPayments: [Payment] {
        activePayments.filter { !isEnded($0) }
    }
    
    private var activeSection: PaymentSection {
        PaymentSection(id: sectionID(activeSectionID), title: "", color: nil, items: items(of: currentPayments))
    }
    
    private var endedSection: PaymentSection {
        PaymentSection(id: sectionID(endedSectionID), title: endedTitle, color: nil, items: items(of: activePayments.filter { isEnded($0) }))
    }
    
    private var pausedSection: PaymentSection {
        PaymentSection(
            id: sectionID(pausedSectionID),
            title: pausedTitle,
            color: nil,
            items: items(of: kindPayments.filter(\.isArchived))
        )
    }
    
    private var categorySections: [PaymentSection] {
        guard let kind else { return [] }
        
        let items = items(of: currentPayments)
        let groups: [PaymentCategory?] = categoryStore.categories(of: CategoryKind(kind)) + [nil]
        let group = self.group
        
        return groups.map { category in
            PaymentSection(
                id: sectionID(category?.id.uuidString ?? noCategorySectionID),
                title: category?.title ?? PaymentCategory.noCategoryTitle,
                color: group.color(of: category?.id.uuidString, or: .category(index: category?.colorIndex)),
                items: items.filter { categoryStore.category(of: $0.payment) == category }
            )
        }
    }
    
    private var group: ShareGroup {
        let payments = activePayments
        let mode = costSettings.activeMode
        let period = costSettings.period
        let key: [AnyHashable] = [
            payments, categoryStore.categories, mode, period, today,
            currency.baseCode, currency.rates, LanguageManager.shared.locale
        ]
        
        return shareCache.value(for: key) {
            shareFactory.payments(payments, mode: mode, period: period, today: today)
        }
    }
    
    private var focusedShare: CostShare? {
        search.isActive ? nil : group.share(id: focus.id)
    }
    
    private var isFocused: Bool {
        focusedShare != nil
    }
    
    private var shownCost: CostSummary {
        guard isFocused else { return group.summary }
        
        return totals.summary(
            of: shown(activePayments),
            mode: costSettings.activeMode,
            period: costSettings.period,
            today: today,
            convert: currency.conversion
        )
    }
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    let actions = PaymentActions()
    let journal = SpendJournalViewModel()
    let search = SearchState()
    let focus = ShareFocus()
    let moveSettler = MoveSettler()
    let titles = CommonTitles()
    
    let router = AppRouter.shared
    
    private let store = PaymentStore.shared
    private let categoryStore = CategoryStore.shared
    private let currency = CurrencyManager.shared
    private let costSettings = CostSettings.shared
    private let sortSettings = SortSettings.shared
    private let factory = PaymentItemFactory()
    private let sorter = PaymentSorter()
    private let totals = TotalsCalculator()
    private let shareFactory = ShareGroupFactory()
    private let shareCache = KeyedCache<ShareGroup>()
    private let activeSectionID = "active"
    private let pausedSectionID = "paused"
    private let endedSectionID = "ended"
    private let noCategorySectionID = "none"
    
    // MARK: - Actions
    
    func add() {
        router.add(segment)
    }
    
    func showCalculation() {
        isShowingCalculation = true
    }
    
    func showOtherResults() {
        guard let otherKind else { return }
        segment = PaymentsSegment(otherKind)
    }
    
    func refreshToday() {
        today = AppDependencies.now
        journal.refreshToday()
    }
    
    // MARK: - Focus
    
    func clearFocus() {
        focus.clear()
        journal.focus.clear()
    }
    
    func keepFocus() {
        focus.keep(in: shares)
        journal.focus.keep(in: journal.shares)
    }
    
    func revealLastAdded() {
        guard let payment = store.lastAdded, payment.kind == kind else { return }
        focus.reveal(shareFactory.categoryID(of: payment), in: group)
    }
    
    func revealPaused() -> UUID? {
        focus.clear()
        return firstPausedID
    }
    
    func fadeHighlight() async {
        guard highlightedID != nil else { return }
        
        try? await Task.sleep(for: .seconds(1.5))
        guard !Task.isCancelled else { return }
        highlightedID = nil
    }
    
    // MARK: - Routing
    
    func openRequestedPayment() {
        guard let id = router.paymentToOpen else { return }
        
        router.paymentToOpen = nil
        isShowingCalculation = false
        journal.isShowingComparison = false
        journal.isShowingMonths = false
        journal.actions.spendToShow = nil
        clearFocus()
        if let payment = store.payment(id: id) {
            actions.show(payment)
        }
    }
    
    func openRequestedSpends() {
        guard router.isOpeningSpends else { return }
        
        router.isOpeningSpends = false
        isShowingCalculation = false
        journal.isShowingComparison = false
        journal.isShowingMonths = false
        actions.paymentToShow = nil
        journal.actions.spendToShow = nil
        journal.showCurrentMonth()
        clearFocus()
    }
    
    // MARK: - Reordering
    
    func move(from offsets: IndexSet, to destination: Int, in section: PaymentSection) {
        let moved = sections.flatMap {
            $0 == section ? $0.items.map(\.id).moved(from: offsets, to: destination) : $0.items.map(\.id)
        }
        let ids = PaymentKind.allCases.flatMap { $0 == kind ? moved : shownIDs(of: $0) }
        
        if actions.reorder(ids) {
            sort = .custom
        }
        
        moveSettler.moved()
    }
    
    // MARK: - Sections
    
    private func sectionID(_ name: String) -> String {
        "\(kind?.rawValue ?? "spends")-\(name)"
    }
    
    private func items(of payments: [Payment]) -> [PaymentItem] {
        let items = shown(payments).filter { search.matches($0.name, $0.purpose) }.map { factory.item(for: $0, today: today) }
        
        return sorter.sorted(items, by: sort, today: today, convert: currency.conversion)
    }
    
    private func shown(_ payments: [Payment]) -> [Payment] {
        group.filtered(payments, by: focusedShare) { shareFactory.categoryID(of: $0) }
    }
    
    private func shownIDs(of kind: PaymentKind) -> [UUID] {
        let payments = store.payments.filter { $0.kind == kind }
        return (items(of: payments.filter { !$0.isArchived }) + items(of: payments.filter(\.isArchived))).map(\.id)
    }
    
    private func isEnded(_ payment: Payment) -> Bool {
        factory.nextDueDate(of: payment, today: today) == nil
    }
}
