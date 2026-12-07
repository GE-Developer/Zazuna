//
//  ExportViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class ExportViewModel {
    var paywall: PaywallReason?
    
    var isPremium: Bool {
        purchases.isPremium
    }
    
    var files: [CSVFile] {
        chosen.map { file(for: $0) }
    }
    
    var fileItems: [ExportFileItem] {
        chosen.map { ExportFileItem(name: file(for: $0).name, count: count(of: $0)) }
    }
    
    var canShare: Bool {
        !chosen.isEmpty
    }
    
    var title: String {
        L10n("Export.title")
    }
    
    var message: String {
        L10n("Export.footer")
    }
    
    var sectionsTitle: String {
        L10n("Export.sections")
    }
    
    var filesTitle: String {
        L10n("Export.files")
    }
    
    var shareTitle: String {
        L10n("\(chosen.count) Export.share")
    }
    
    private var excluded: Set<ExportSection> {
        didSet { defaults.set(excluded.map(\.rawValue), forKey: excludedKey) }
    }
    
    private var chosen: [ExportSection] {
        chooser.chosen
    }
    
    private var chooser: ExportChooser {
        ExportChooser(counts: Dictionary(uniqueKeysWithValues: ExportSection.allCases.map { ($0, count(of: $0)) }), excluded: excluded)
    }
    
    private var journalKey: String {
        let rates = currency.rates?.updatedAt.timeIntervalSinceReferenceDate ?? 0
        return "\(spendStore.revision)-\(incomeStore.revision)-\(goalMoves.revision)-\(goalStore.goals.hashValue)-\(debtStore.revision)-\(currency.baseCode)-\(language.currentLanguageID)-\(rates)"
    }
    
    private var goalsFile: CSVFile {
        goalExporter.file(for: goalMoves.allMoves, goals: goalStore.goals, today: .now, exchange: currency.convert) { id in
            incomeStore.spend(id: id).map { spendFactory.item(for: $0).title }
        }
    }
    
    @ObservationIgnored private var cachedFiles: [ExportSection: (key: String, file: CSVFile)] = [:]
    
    private let store = PaymentStore.shared
    private let spendStore = SpendStore.shared
    private let incomeStore = SpendStore.incomes
    private let goalStore = GoalStore.shared
    private let goalMoves = GoalMoveStore.shared
    private let goalExporter = GoalExporter()
    private let debtStore = DebtStore.shared
    private let debtExporter = DebtExporter()
    private let categoryStore = CategoryStore.shared
    private let purchases = PurchaseManager.shared
    private let currency = CurrencyManager.shared
    private let language = LanguageManager.shared
    private let paymentExporter = PaymentExporter()
    private let spendExporter = SpendExporter()
    private let spendFactory = SpendItemFactory()
    private let totals = MonthTotals()
    private let defaults = UserDefaults.standard
    private let excludedKey = AppStorageKey.exportExcluded.key
    
    init() {
        let stored = defaults.stringArray(forKey: excludedKey) ?? []
        excluded = Set(stored.compactMap(ExportSection.init(rawValue:)))
    }
    
    func title(of section: ExportSection) -> String {
        section.title
    }
    
    func subtitle(of section: ExportSection) -> String {
        let count = count(of: section)
        guard count > 0 else { return L10n("Export.empty") }
        
        switch section {
        case .payments:
            return L10n("Export.payments.detail") + "\n" + L10n("\(count) Export.records")
        case .spends, .income, .goals, .debts:
            return L10n("\(count) Export.records")
        }
    }
    
    func isAvailable(_ section: ExportSection) -> Bool {
        chooser.isAvailable(section)
    }
    
    func isOn(_ section: ExportSection) -> Bool {
        chooser.isOn(section)
    }
    
    func set(_ section: ExportSection, isOn: Bool) {
        if isOn {
            excluded.remove(section)
        } else {
            excluded.insert(section)
        }
    }
    
    func unlock() {
        paywall = .export
    }
    
    private func count(of section: ExportSection) -> Int {
        switch section {
        case .payments: store.payments.count
        case .spends: spendStore.allSpends().count
        case .income: incomeStore.allSpends().count
        case .goals: goalMoves.allMoves.count
        case .debts: debtStore.debts.count
        }
    }
    
    private func file(for section: ExportSection) -> CSVFile {
        let key = section == .payments ? "\(store.payments.hashValue)-\(categoryStore.categories.hashValue)" : journalKey
        if let cached = cachedFiles[section], cached.key == key { return cached.file }
        
        let file = switch section {
        case .payments: paymentExporter.file(for: store.payments, today: .now) { categoryStore.category(id: $0.categoryID) }
        case .spends: journalFile(.spending)
        case .income: journalFile(.income)
        case .goals: goalsFile
        case .debts: debtExporter.file(for: debtStore.debts, today: .now) { debtStore.payments(of: $0) }
        }
        
        cachedFiles[section] = (key: key, file: file)
        return file
    }
    
    private func journalFile(_ kind: JournalKind) -> CSVFile {
        spendExporter.file(
            for: SpendStore.store(for: kind).allSpends(),
            kind: kind,
            today: .now,
            baseCode: currency.baseCode,
            baseAmount: totals.baseAmount,
            category: spendFactory.category
        )
    }
}
