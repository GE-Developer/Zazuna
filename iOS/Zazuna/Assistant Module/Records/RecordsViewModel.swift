//
//  RecordsViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class RecordsViewModel {
    var isEmpty: Bool {
        list?.refs.isEmpty == true
    }
    
    var refs: [TargetRef] {
        list?.refs ?? []
    }
    
    var total: MoneyStrings? {
        list.map { money.trimmedStrings($0.total, code: $0.baseCode) }
    }
    
    var notes: [String] {
        guard let list else { return [] }
        
        return [
            list.income.map { String(format: L10n("Chat.income"), money.trimmedStrings($0, code: list.baseCode).full) },
            CostSummary.excludedText(count: list.missingRates)
        ].compactMap(\.self)
    }
    
    var loadKey: [AnyHashable] {
        [
            spendStore.revision,
            incomeStore.revision,
            paymentStore.revision,
            categoryStore.revision,
            currency.snapshot,
            Calendar.zazuna.dayString(from: today),
            languages.currentLanguageID
        ]
    }
    
    private var today = AppDependencies.now
    private var list: SearchRecordList?
    private var loadedKey: [AnyHashable]?
    
    private var money: MoneyFormatter {
        MoneyFormatter(locale: languages.locale)
    }
    
    private var rows: CardRowFactory {
        CardRowFactory(calendar: .zazuna, now: today)
    }
    
    let title: String
    let period: String
    let emptyTitle = L10n("Chat.nothingFound")
    let spends = SpendActions()
    let payments = PaymentActions()
    
    private let query: SearchQuery
    private let manager: AssistantManager
    private let reader = RecordReader()
    private let spendStore = SpendStore.shared
    private let incomeStore = SpendStore.incomes
    private let paymentStore = PaymentStore.shared
    private let categoryStore = CategoryStore.shared
    private let currency = CurrencyManager.shared
    private let languages = LanguageManager.shared
    
    init(route: RecordsRoute, manager: AssistantManager) {
        title = route.title
        period = route.period
        query = route.query
        self.manager = manager
    }
    
    func row(at index: Int) -> CardRowItem {
        rows.item(for: refs[index], id: index)
    }
    
    func open(_ ref: TargetRef) {
        switch reader.value(of: ref.opened) {
        case .spend(let spend): spends.spendToShow = spend
        case .payment(let payment): payments.show(payment)
        default: break
        }
    }
    
    func refreshToday() {
        today = AppDependencies.now
    }
    
    func load() async {
        guard loadKey != loadedKey else { return }
        guard let loaded = await KeyedLoad.value(key: { loadKey }, load: { try await manager.records(of: query, now: AppDependencies.now) }) else { return }
        
        list = loaded.value
        loadedKey = loaded.key
    }
}
