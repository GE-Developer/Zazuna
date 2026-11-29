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
    var isSearchShown = false
    var isSearchPresented = false
    var searchText = ""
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
        guard !isSearching, !isFocused else { return [] }
        return store.lockedPayments.filter { $0.kind == kind }.map { factory.item(for: $0, today: today) }
    }
    
    var shares: [CostShare] {
        group.shares
    }
    
    var lastAddedPayment: Payment? {
        store.lastAdded
    }
    
    var query: String {
        searchText.trimmingCharacters(in: .whitespaces)
    }
    
    var isSearching: Bool {
        !query.isEmpty
    }
    
    var isSearchActive: Bool {
        isSearchShown || isSearchPresented || isSearching
    }
    
    var hasNoResults: Bool {
        isSearching && sections.isEmpty
    }
    
    var otherResultsText: String? {
        guard hasNoResults, let otherKind else { return nil }
        
        let count = store.payments.filter { $0.kind == otherKind && matchesQuery($0) }.count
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
    
    var isHeaderShown: Bool {
        !isSearchActive && (kind == nil ? journal.hasSpends : hasPayments || hasLockedPayments)
    }
    
    var headerTitle: String {
        kind == nil ? journal.headerTitle : costTitle
    }
    
    var headerAmount: MoneyStrings {
        kind == nil ? journal.headerAmount : money.strings(shownCost.amount, code: currency.baseCode)
    }
    
    var headerShares: [CostShare] {
        kind == nil ? journal.shares : shares
    }
    
    var headerFocus: ShareFocus {
        kind == nil ? journal.focus : focus
    }
    
    var headerNotes: [String] {
        kind == nil ? journal.notes : shownCost.footerNotes
    }
    
    var canReorder: Bool {
        !isGroupedByCategory && !isSearching && !isFocused
    }
    
    var costTitle: String {
        costSettings.activeMode.title(for: costSettings.period)
    }
    
    var title: String {
        L10n("Payments.title")
    }
    
    var addTitle: String {
        segment.addTitle
    }
    
    var segmentTitle: String {
        L10n("Segment.title")
    }
    
    var searchPrompt: String {
        L10n("Payments.Search.prompt")
    }
    
    var noResultsTitle: String {
        L10n("Catalog.Empty.title")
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
    
    var noCategoryTitle: String {
        L10n("Payments.Section.noCategory")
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
    
    var settingsTitle: String {
        L10n("Settings.title")
    }
    
    var closeTitle: String {
        L10n("Settings.close")
    }
    
    var costHint: String {
        L10n("Payments.Cost.hint")
    }
    
    var pausedHint: String {
        L10n("Payments.paused.hint")
    }
    
    private var today = Date.now
    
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
                title: category?.title ?? noCategoryTitle,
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
        guard focus.id != nil, !isSearchActive else { return nil }
        return focus.share(in: shares)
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
            today: today
        ) {
            currency.convertToBase($0, from: $1)
        }
    }
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    let actions = PaymentActions()
    let journal = SpendJournalViewModel()
    let focus = ShareFocus()
    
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
    
    func add() {
        router.add(segment)
    }
    
    func showCalculation() {
        isShowingCalculation = true
    }
    
    func showSearch() {
        isSearchShown = true
    }
    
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
    
    func refreshToday() {
        today = .now
        journal.refreshToday()
    }
    
    func showOtherResults() {
        otherKind.map { segment = PaymentsSegment($0) }
    }
    
    func fadeHighlight() async {
        guard highlightedID != nil else { return }
        
        try? await Task.sleep(for: .seconds(1.5))
        guard !Task.isCancelled else { return }
        highlightedID = nil
    }
    
    func openRequestedPayment() {
        guard let id = router.paymentToOpen else { return }
        
        router.paymentToOpen = nil
        isShowingCalculation = false
        journal.isShowingComparison = false
        journal.isShowingMonths = false
        journal.actions.spendToShow = nil
        clearFocus()
        store.payment(id: id).map(actions.show)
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
    
    func move(from offsets: IndexSet, to destination: Int, in section: PaymentSection) {
        let moved = sections.flatMap {
            $0 == section ? $0.items.map(\.id).moved(from: offsets, to: destination) : $0.items.map(\.id)
        }
        let ids = PaymentKind.allCases.flatMap { $0 == kind ? moved : shownIDs(of: $0) }
        
        if actions.reorder(ids) {
            sort = .custom
        }
    }
    
    private func sectionID(_ name: String) -> String {
        "\(kind?.rawValue ?? "spends")-\(name)"
    }
    
    private func items(of payments: [Payment]) -> [PaymentItem] {
        let items = shown(payments).filter { matchesQuery($0) }.map { factory.item(for: $0, today: today) }
        
        return sorter.sorted(items, by: sort, today: today) {
            currency.convertToBase($0, from: $1)
        }
    }
    
    private func shown(_ payments: [Payment]) -> [Payment] {
        guard let share = focusedShare else { return payments }
        
        let group = self.group
        return payments.filter { group.contains(shareFactory.categoryID(of: $0), in: share) }
    }
    
    private func shownIDs(of kind: PaymentKind) -> [UUID] {
        let payments = store.payments.filter { $0.kind == kind }
        return (items(of: payments.filter { !$0.isArchived }) + items(of: payments.filter(\.isArchived))).map(\.id)
    }
    
    private func isEnded(_ payment: Payment) -> Bool {
        factory.item(for: payment, today: today).dueDate == nil
    }
    
    private func matchesQuery(_ payment: Payment) -> Bool {
        !isSearching
        || payment.name.localizedStandardContains(query)
        || payment.purpose.localizedStandardContains(query)
    }
}
