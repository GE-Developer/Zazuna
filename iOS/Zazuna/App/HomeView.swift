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
            .appSheets(isActive: !router.isShowingAssistant)
            .fullScreenCover(item: $router.assistant) { AssistantCover(entry: $0) }
    }
}

// MARK: - Builder
extension HomeView {
    private var content: some View {
        TabView(selection: $router.selectedTab) {
            Tab(value: RootTab.trends) {
                screen { TrendsView() }
            } label: {
                tabLabel(.trends, title: vm.trendsTitle)
            }
            
            Tab(value: RootTab.home) {
                screen { PaymentsView() }
            } label: {
                tabLabel(.home, title: vm.homeTitle)
            }
            
            Tab(value: RootTab.income) {
                screen { IncomeView() }
            } label: {
                tabLabel(.income, title: vm.incomeTitle)
            }
            
            Tab(value: RootTab.assets) {
                screen { AssetsView() }
            } label: {
                tabLabel(.assets, title: vm.assetsTitle)
            }
        }
        .minimizingTabBar()
    }
    
    private func tabLabel(_ tab: RootTab, title: String) -> some View {
        Label {
            Text(title)
        } icon: {
            Image.system.tab(tab)
        }
    }
    
    private func screen<Root: View>(@ViewBuilder root: () -> Root) -> some View {
        NavigationStack(root: root)
            .barStyle()
    }
}
