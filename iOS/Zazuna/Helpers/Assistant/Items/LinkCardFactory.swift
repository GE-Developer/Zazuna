//
//  LinkCardFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct LinkCardFactory {
    let rows: CardRowFactory
    
    func item(for card: LinkCard, id: UUID) -> LinkItem {
        guard let target = card.target else {
            return LinkItem(id: id, title: title(of: card.screen ?? .settings), link: card)
        }
        
        let row = rows.item(for: target)
        return LinkItem(id: id, title: row.isDeleted ? L10n("Assistant.gone") : row.name, link: row.isDeleted ? nil : card)
    }
    
    private func title(of screen: AssistantScreen) -> String {
        switch screen {
        case .trends: RootTab.trends.title
        case .subscriptions: PaymentsSegment.subscriptions.title
        case .bills: PaymentsSegment.bills.title
        case .oneTime: L10n("Spends.title")
        case .regularIncome: L10n("Income.Plan.title")
        case .oneTimeIncome: L10n("Assistant.type.income")
        case .goals: IncomeSegment.goals.title
        case .assets: AssetsSegment.assets.title
        case .debts: AssetsSegment.debts.title
        case .lent: DebtKind.lent.title
        case .settings: CommonTitles().settings
        case .account: L10n("Account.title")
        case .appearance: L10n("Appearance.title")
        case .language: L10n("Language.title")
        case .currency: L10n("Settings.currency")
        case .entryCurrency: L10n("Settings.entryCurrency")
        case .data: L10n("Settings.Section.data")
        case .imports: L10n("Settings.import")
        case .export: L10n("Export.title")
        case .paywall: L10n("Paywall.title.ultra")
        case .categories: L10n("PaymentForm.categories")
        case .balance: L10n("Balance.title")
        case .compare: L10n("Compare.action")
        case .newExpense: L10n("Spends.new")
        case .about: L10n("About.title")
        case .privacy: L10n("About.privacy")
        case .terms: L10n("Paywall.terms")
        }
    }
}
