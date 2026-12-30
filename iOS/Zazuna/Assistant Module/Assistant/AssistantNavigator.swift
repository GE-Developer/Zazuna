//
//  AssistantNavigator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct AssistantNavigator {
    let writer: CardWriter
    
    private let router = AppRouter.shared
    private let purchases = PurchaseManager.shared
    private let balance = BalanceService.shared
    private let reader = RecordReader()
    
    func show(_ target: TargetRef) {
        switch reader.value(of: target.opened) {
        case .spend(let spend): writer.spends.spendToShow = spend
        case .payment(let payment): writer.payments.show(payment)
        case .plan(let plan): writer.plans.show(plan)
        case .goal(let goal): writer.goals.show(goal)
        case .goalMove(let move): show(.goal(move.goalID))
        case .debt(let debt): writer.debts.show(debt)
        case .repayment(let repayment): show(.debt(repayment.debtID))
        case .asset(let asset): writer.assets.show(asset)
        case .ledgerEntry(let entry): writer.entries.entryToShow = entry
        case .balanceRecord, .category, .paidMark, nil: break
        }
    }
    
    func edit(_ target: TargetRef) {
        switch reader.value(of: target) {
        case .spend(let spend): writer.spends.edit(spend)
        case .payment(let payment): writer.payments.edit(payment)
        case .plan(let plan): writer.plans.edit(plan)
        case .goal(let goal): writer.goals.edit(goal)
        case .goalMove(let move): writer.moves.edit(move)
        case .debt(let debt): writer.debts.edit(debt)
        case .repayment(let repayment): writer.repayments.edit(repayment)
        case .asset(let asset): writer.assets.edit(asset)
        case .ledgerEntry(let entry): writer.entries.edit(entry)
        case .balanceRecord(let record): router.openBalanceForm(balance.editDraft(for: record))
        case .category, .paidMark, nil: show(target)
        }
    }
    
    func open(_ screen: AssistantScreen) {
        switch screen {
        case .trends:
            router.select(.trends)
        case .subscriptions:
            show(.home, segment: .subscriptions)
        case .bills:
            show(.home, segment: .bills)
        case .oneTime, .compare:
            show(.home, segment: .spends)
        case .regularIncome:
            show(.income, segment: .recurring)
        case .oneTimeIncome:
            show(.income, segment: .oneTime)
        case .goals:
            show(.income, segment: .goals)
        case .assets:
            show(.assets, segment: .assets)
        case .debts, .lent:
            show(.assets, segment: .debts)
        case .settings:
            router.openSettings(at: nil)
        case .account:
            router.openSettings(at: .account)
        case .appearance:
            router.openSettings(at: .appearance)
        case .language:
            router.openSettings(at: .language)
        case .currency:
            router.openSettings(at: .currency)
        case .entryCurrency:
            router.openSettings(at: .entryCurrency)
        case .data:
            router.openSettings(at: .data)
        case .imports:
            router.openSettings(at: .imports)
        case .export:
            router.openSettings(at: .export)
        case .about:
            router.openSettings(at: .about)
        case .paywall:
            openPaywall()
        case .newExpense:
            router.addSpend()
        case .categories, .balance, .privacy, .terms:
            break
        }
    }
    
    func url(of screen: AssistantScreen) -> URL? {
        switch screen {
        case .privacy: AppLink.privacy.url
        case .terms: AppLink.terms.url
        default: nil
        }
    }
    
    private func show(_ tab: RootTab, segment: PaymentsSegment) {
        router.segment = segment
        router.select(tab)
    }
    
    private func show(_ tab: RootTab, segment: IncomeSegment) {
        router.incomeSegment = segment
        router.select(tab)
    }
    
    private func show(_ tab: RootTab, segment: AssetsSegment) {
        router.assetsSegment = segment
        router.select(tab)
    }
    
    private func openPaywall() {
        if purchases.tier < .ultra, purchases.canPurchase {
            router.paywall = .ultra
        } else {
            router.openSettings(at: nil)
        }
    }
}
