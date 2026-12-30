//
//  BalanceViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class BalanceViewModel {
    var form: BalanceDraft?
    
    var header: BalanceHeaderItem? {
        service.current.map { factory.header(of: $0.summary, baseCode: $0.baseCode) }
    }
    
    var groups: [BalanceGroup] {
        let rows = store.records.map { record in
            let loaded = steps[record.id]
            return BalanceStep(record: record, isStart: store.isStart(record), difference: loaded?.difference, excludedCount: loaded?.excludedCount ?? 0)
        }
        
        return factory.groups(of: rows, baseCode: stepsCode ?? currency.baseCode, today: today)
    }
    
    var stepsKey: [AnyHashable] {
        service.key
    }
    
    var isOn: Bool {
        settings.isOn
    }
    
    private var today = AppDependencies.now
    private var steps: [UUID: BalanceStep] = [:]
    private var stepsCode: String?
    
    let title = L10n("Balance.title")
    let adjustTitle = L10n("Balance.adjust")
    let titles = CommonTitles()
    let actions = BalanceActions()
    
    private let store = BalanceStore.shared
    private let service = BalanceService.shared
    private let settings = BalanceSettings.shared
    private let currency = CurrencyManager.shared
    private let factory = BalanceItemFactory()
    
    func adjust() {
        form = service.newDraft()
    }
    
    func open(_ item: BalanceRowItem) {
        form = service.editDraft(for: item.record)
    }
    
    func requestDelete(_ item: BalanceRowItem) {
        actions.requestDelete(item.record)
    }
    
    func refreshToday() {
        today = AppDependencies.now
    }
    
    func loadSteps() async {
        guard let loaded = await KeyedLoad.value(key: { service.key }, load: { try await (code: currency.baseCode, steps: service.steps()) }) else { return }
        
        steps = Dictionary(loaded.value.steps.map { ($0.id, $0) }) { first, _ in first }
        stepsCode = loaded.value.code
    }
}
