//
//  HomeView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct HomeView: View {
    @State private var vm = HomeViewModel()
    @State private var router = AppRouter.shared
    
    var body: some View {
        content
            .minimizingTabBar()
            .sheet(item: $router.catalogKind) { CatalogView(kind: $0).trackedSheet() }
            .sheet(isPresented: $router.isShowingSettings) { SettingsView().trackedSheet() }
            .sheet(item: $router.assetForm, content: assetForm)
            .sheet(item: $router.spendForm, content: spendForm)
            .sheet(item: $router.entryForm, content: entryForm)
            .sheet(item: $router.incomePlanForm, content: incomePlanForm)
            .sheet(item: $router.goalForm, content: goalForm)
            .sheet(item: $router.goalMoveForm, content: goalMoveForm)
            .sheet(item: $router.debtForm, content: debtForm)
            .sheet(item: $router.debtPaymentForm, content: debtPaymentForm)
            .paywall($router.paywall, onDismiss: router.continueAdding)
    }
}

// MARK: - Builder
extension HomeView {
    private var content: some View {
        TabView(selection: $router.selectedTab) {
            Tab(value: RootTab.trends) {
                screen { TrendsView() }
            } label: {
                tabIcon(.trends, title: vm.trendsTitle)
            }
            
            Tab(value: RootTab.home) {
                screen { PaymentsView() }
            } label: {
                tabIcon(.home, title: vm.homeTitle)
            }
            
            Tab(value: RootTab.income) {
                screen { IncomeView() }
            } label: {
                tabIcon(.income, title: vm.incomeTitle)
            }
            
            Tab(value: RootTab.assets) {
                screen { AssetsView() }
            } label: {
                tabIcon(.assets, title: vm.assetsTitle)
            }
        }
    }
    
    private func assetForm(_ asset: Asset) -> some View {
        NavigationStack {
            AssetFormView(asset: asset)
        }
        .barStyle()
        .trackedSheet()
    }
    
    private func spendForm(_ spend: Spend) -> some View {
        NavigationStack {
            SpendFormView(spend: spend)
        }
        .barStyle()
        .trackedSheet()
    }
    
    private func entryForm(_ entry: AssetEntry) -> some View {
        NavigationStack {
            AssetEntryFormView(entry: entry)
        }
        .barStyle()
        .trackedSheet()
    }
    
    private func incomePlanForm(_ plan: IncomePlan) -> some View {
        NavigationStack {
            IncomePlanFormView(plan: plan)
        }
        .barStyle()
        .trackedSheet()
    }
    
    private func goalForm(_ goal: Goal) -> some View {
        NavigationStack {
            GoalFormView(goal: goal)
        }
        .barStyle()
        .trackedSheet()
    }
    
    private func goalMoveForm(_ move: GoalMove) -> some View {
        NavigationStack {
            GoalMoveFormView(move: move)
        }
        .barStyle()
        .trackedSheet()
    }
    
    private func debtForm(_ debt: Debt) -> some View {
        NavigationStack {
            DebtFormView(debt: debt)
        }
        .barStyle()
        .trackedSheet()
    }
    
    private func debtPaymentForm(_ payment: DebtPayment) -> some View {
        NavigationStack {
            DebtPaymentFormView(payment: payment)
        }
        .barStyle()
        .trackedSheet()
    }
    
    private func tabIcon(_ tab: RootTab, title: String) -> some View {
        Image.system.tab(tab)
            .accessibilityLabel(title)
    }
    
    private func screen<Root: View>(@ViewBuilder root: () -> Root) -> some View {
        NavigationStack(root: root)
            .barStyle()
    }
}
