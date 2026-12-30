//
//  AppSheetsModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AppSheetsModifier: ViewModifier {
    @State private var router = AppRouter.shared
    
    let isActive: Bool
    
    func body(content: Content) -> some View {
        content
            .sheet(item: active($router.catalogKind)) { kind in SheetStack { CatalogView(kind: kind) } }
            .sheet(isPresented: active($router.isShowingSettings)) { SettingsView().trackedSheet() }
            .sheet(item: active($router.assetForm)) { asset in SheetStack { AssetFormView(asset: asset) } }
            .sheet(item: active($router.spendForm)) { spend in SheetStack { SpendFormView(spend: spend, isPrefilled: spend.id == router.prefilledSpendID) } }
            .sheet(item: active($router.entryForm)) { entry in SheetStack { AssetEntryFormView(entry: entry) } }
            .sheet(item: active($router.incomePlanForm)) { plan in SheetStack { IncomePlanFormView(plan: plan) } }
            .sheet(item: active($router.goalForm)) { goal in SheetStack { GoalFormView(goal: goal) } }
            .sheet(item: active($router.goalMoveForm)) { move in SheetStack { GoalMoveFormView(move: move) } }
            .sheet(item: active($router.debtForm)) { debt in SheetStack { DebtFormView(debt: debt) } }
            .sheet(item: active($router.debtPaymentForm)) { payment in SheetStack { DebtPaymentFormView(payment: payment) } }
            .balanceForm(active($router.balanceForm))
            .paywall(active($router.paywall)) { router.continueAdding() }
    }
}

// MARK: - Logic
extension AppSheetsModifier {
    private func active(_ isPresented: Binding<Bool>) -> Binding<Bool> {
        isActive ? isPresented : .constant(false)
    }
    
    private func active<Item>(_ item: Binding<Item?>) -> Binding<Item?> {
        isActive ? item : .constant(nil)
    }
}
