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
    @ObservationIgnored private var cachedFiles: [ExportSection: (key: String, file: CSVFile)] = [:]
    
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
        let moves = goalMoves.allMoves
        let incomes = incomeStore.spends(ids: moves.compactMap(\.incomeID))
        let titles = Dictionary(incomes.map { ($0.id, spendFactory.item(for: $0).title) }) { first, _ in first }
        return goalExporter.file(for: moves, goals: goalStore.goals, today: AppDependencies.now, exchange: currency.exchange) { titles[$0] }
    }
    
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
    private let defaults = AppDependencies.defaults
    private let excludedKey = AppStorageKey.exportExcluded.key
    
    init() {
        let stored = defaults.stringArray(forKey: excludedKey) ?? []
        excluded = Set(stored.compactMap { ExportSection(rawValue: $0) })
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
        case .spends: spendStore.count()
        case .income: incomeStore.count()
        case .goals: goalMoves.allMoves.count
        case .debts: debtStore.debts.count
        }
    }
    
    private func file(for section: ExportSection) -> CSVFile {
        switch section {
        case .payments: cachedFile(for: section) { paymentExporter.file(for: store.payments, today: AppDependencies.now) { categoryStore.category(id: $0.categoryID) } }
        case .spends: journalFile(.spending)
        case .income: journalFile(.income)
        case .goals: cachedFile(for: section) { goalsFile }
        case .debts: cachedFile(for: section) { debtExporter.file(for: debtStore.debts, today: AppDependencies.now) { debtStore.payments(of: $0) } }
        }
    }
    
    private func cachedFile(for section: ExportSection, make: () -> CSVFile) -> CSVFile {
        let key = section == .payments ? "\(store.payments.hashValue)-\(categoryStore.categories.hashValue)" : journalKey
        if let cached = cachedFiles[section], cached.key == key { return cached.file }
        
        let file = make()
        cachedFiles[section] = (key: key, file: file)
        return file
    }
    
    private func journalFile(_ kind: JournalKind) -> CSVFile {
        let baseCode = currency.baseCode
        let convert = currency.conversion
        let titles = Dictionary(categoryStore.categories(of: kind.categoryKind).map { ($0.id, $0.title) }) { first, _ in first }
        
        return spendExporter.file(
            kind: kind,
            today: AppDependencies.now,
            baseCode: baseCode,
            baseAmount: { SpendCalculator().baseAmount(of: $0, baseCode: baseCode, convert: convert) },
            category: { spend in spend.categoryID.flatMap { titles[$0] } },
            load: { [journal = SpendStore.store(for: kind)] in try await journal.load() }
        )
    }
}
