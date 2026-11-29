//
//  CatalogViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class CatalogViewModel {
    var searchText = ""
    var isSearching = false
    var newPayment: Payment?
    
    var sections: [CatalogSection] {
        guard query.isEmpty else { return foundSections }
        
        switch kind {
        case .subscription:
            return [
                CatalogSection(title: popularTitle, services: subscriptions.filter(\.isPopular)),
                CatalogSection(title: othersTitle, services: subscriptions.filter { !$0.isPopular })
            ]
        case .expense:
            return expenseSections
        }
    }
    
    var title: String {
        kind.addTitle
    }
    
    var popularTitle: String {
        L10n("Catalog.popular")
    }
    
    var othersTitle: String {
        L10n("Catalog.others")
    }
    
    var searchPrompt: String {
        L10n("Payments.Search.prompt")
    }
    
    var customTitle: String {
        L10n("Catalog.custom")
    }
    
    var emptyTitle: String {
        L10n("Catalog.Empty.title")
    }
    
    var emptyMessage: String {
        L10n("Catalog.Empty.message")
    }
    
    var closeTitle: String {
        L10n("Settings.close")
    }
    
    private var foundSections: [CatalogSection] {
        let kinds = [kind] + PaymentKind.allCases.filter { $0 != kind }
        
        return kinds.compactMap { kind in
            let found = services(of: kind).filter { matchesQuery($0) }
            return found.isEmpty ? nil : CatalogSection(title: kind.pluralTitle, services: found)
        }
    }
    
    private var expenseSections: [CatalogSection] {
        DefaultCategory.presets(for: .expense).compactMap { category in
            let services = expenses.filter { $0.category == category }
            return services.isEmpty ? nil : CatalogSection(title: category.title, services: services)
        }
    }
    
    private var query: String {
        searchText.trimmingCharacters(in: .whitespaces)
    }
    
    let kind: PaymentKind
    
    private let categoryStore = CategoryStore.shared
    private let currency = CurrencyManager.shared
    private let subscriptions = ServiceCatalog.shared.services.sorted {
        $0.name.localizedStandardCompare($1.name) == .orderedAscending
    }
    private let expenses = ExpensePreset.allCases.map {
        ServicePreset(
            name: $0.title,
            website: "",
            category: $0.category,
            colorHex: $0.colorHex,
            isPopular: false,
            cycle: $0.cycle,
            logo: nil,
            expense: $0
        )
    }
    
    init(kind: PaymentKind) {
        self.kind = kind
    }
    
    func payment(for service: ServicePreset) -> Payment {
        Payment(
            kind: service.category.kind.paymentKind ?? .subscription,
            name: service.name,
            currencyCode: currency.entryCode,
            cycle: service.cycle ?? .monthly,
            firstBillDate: .now,
            categoryID: categoryStore.category(for: service.category)?.id,
            website: service.website,
            icon: service.icon,
            colorHex: service.colorHex
        )
    }
    
    func customPayment() -> Payment {
        Payment(
            kind: kind,
            name: query,
            currencyCode: currency.entryCode,
            firstBillDate: .now
        )
    }
    
    private func services(of kind: PaymentKind) -> [ServicePreset] {
        kind == .subscription ? subscriptions : expenses
    }
    
    private func matchesQuery(_ service: ServicePreset) -> Bool {
        service.name.localizedStandardContains(query) || service.website.localizedStandardContains(query)
    }
}
