//
//  IncomeView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct IncomeView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var vm = IncomeViewModel()
    
    var body: some View {
        content
            .rootTitle(vm.title)
            .toolbar { toolbar }
            .spendAlerts(vm.journal.actions)
            .incomePlanAlerts(vm.planActions)
            .goalAlerts(vm.goals.actions)
            .spendDetails(vm.journal.actions)
            .incomePlanDetails(vm.planActions)
            .goalDetails(vm.goals.actions)
            .closableSheet(isPresented: $vm.isShowingCalculation, closeTitle: vm.closeTitle) { TotalCalculationView(scope: .income) }
            .closableSheet(isPresented: Bindable(vm.journal).isShowingMonths, closeTitle: vm.closeTitle) { JournalMonthsView(vm: vm.journal) }
            .onDayChange(perform: vm.refreshToday)
            .onChange(of: vm.journal.saveCount) { withTransaction(Transaction(animation: nil)) { vm.journal.showLastSaved() } }
            .onChange(of: vm.segment) { vm.segmentChanged() }
            .onChange(of: vm.isSearchActive) { vm.clearFocus() }
            .onChange(of: vm.shares) { vm.keepFocus() }
            .onChange(of: vm.journal.shares) { vm.keepFocus() }
            .onChange(of: vm.goals.shares) { vm.keepFocus() }
            .onChange(of: vm.goals.lastAddedGoal) { vm.goals.revealLastAdded() }
            .onChange(of: vm.journal.lastAddedSpend) { vm.journal.revealLastAdded() }
            .onChange(of: vm.lastAddedPlan) { vm.revealLastAddedPlan() }
    }
}

// MARK: - Builder
extension IncomeView {
    private var content: some View {
        ScrollViewReader(content: list)
    }
    
    private func list(_ proxy: ScrollViewProxy) -> some View {
        let expected = vm.segment == .recurring ? vm.expectedItems : []
        
        return List {
            Section {
                segmentPicker
                header(proxy)
            }
            
            switch vm.segment {
            case .recurring: plans(expected)
            case .oneTime: SpendJournal(vm: vm.journal, query: vm.query)
            case .goals: GoalList(vm: vm.goals)
            }
        }
        .searchOnDemand(
            isShown: $vm.isSearchShown,
            text: $vm.searchText,
            isPresented: $vm.isSearchPresented,
            prompt: vm.searchPrompt
        )
        .compactTopMargin()
        .listScreenStyle(glow: Color.zazuna.glow)
    }
    
    private var segmentPicker: some View {
        SegmentedPicker(
            title: vm.segmentTitle,
            values: IncomeSegment.allCases,
            selection: $vm.segment,
            label: \.title
        )
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
        .listRowBackground(Color.zazuna.clear)
    }
    
    @ViewBuilder
    private func header(_ proxy: ScrollViewProxy) -> some View {
        if vm.isHeaderShown {
            CostHeader(
                title: vm.headerTitle,
                amount: vm.headerAmount,
                shares: vm.headerShares,
                focus: vm.headerFocus,
                topInset: Metrics.segmentGap
            ) {
                caption
            } footer: {
                CostFooter(notes: vm.headerNotes) {
                    footerLink(proxy)
                }
            }
        }
    }
    
    @ViewBuilder
    private var caption: some View {
        switch vm.segment {
        case .recurring: CaptionButton(title: vm.headerTitle, hint: vm.costHint, action: vm.showCalculation)
        case .oneTime: CaptionButton(title: vm.journal.headerTitle, hint: vm.journal.monthHint, action: vm.journal.showMonths)
        case .goals: CostCaption(title: vm.goals.captionText).fitsOneLine().capsuleBackground(Color.zazuna.clear)
        }
    }
    
    @ViewBuilder
    private func footerLink(_ proxy: ScrollViewProxy) -> some View {
        if vm.segment == .goals, let needText = vm.goals.needText {
            Text(needText)
        } else if let pausedText = vm.pausedText {
            FooterLink(title: pausedText, image: Image.system.expand, hint: vm.pausedHint) {
                showPaused(with: proxy)
            }
        }
    }
    
    @ViewBuilder
    private func plans(_ expected: [ExpectedItem]) -> some View {
        if !vm.hasPlans {
            plansEmptyState
        } else if vm.hasNoResults {
            noResults
        } else {
            expectedSection(expected)
            planSection(vm.laterItems(after: expected), title: vm.laterTitle)
            planSection(vm.pausedItems, title: vm.pausedTitle)
        }
    }
    
    @ViewBuilder
    private func expectedSection(_ items: [ExpectedItem]) -> some View {
        if !items.isEmpty {
            Section {
                ForEach(items, content: expectedRow)
            } header: {
                SectionTitle(title: vm.expectedTitle)
            }
        }
    }
    
    @ViewBuilder
    private func planSection(_ items: [IncomePlanItem], title: String) -> some View {
        if !items.isEmpty {
            Section {
                ForEach(items, content: planRow)
            } header: {
                SectionTitle(title: title)
            }
        }
    }
    
    private var plansEmptyState: some View {
        EmptyStateView(title: vm.emptyTitle, message: vm.emptyMessage, actionTitle: vm.addTitle, action: vm.addPlan)
            .listRowBackground(Color.zazuna.clear)
    }
    
    private var noResults: some View {
        EmptyStateView(image: Image.system.search, title: vm.noResultsTitle, message: vm.noResultsMessage)
            .listRowBackground(Color.zazuna.clear)
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            SettingsButton(title: vm.settingsTitle)
        }
        
        SearchToolbarButton(title: vm.searchPrompt, isAvailable: vm.hasSearch && !vm.isSearchShown, action: vm.showSearch)
        
        ToolbarItem(placement: .primaryAction) {
            AddButton(title: vm.addTitle, action: vm.add)
        }
    }
    
    private func expectedRow(_ item: ExpectedItem) -> some View {
        ExpectedRow(item: item) { receive(item) }
            .rowPadding()
            .contentShape(.rect)
            .onTapGesture { vm.openReceipt(item) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.accessibilityLabel)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { vm.openReceipt(item) }
            .accessibilityAction(named: item.markLabel) { receive(item) }
            .accessibilityAction(named: vm.skipTitle) { skip(item) }
            .swipeActions(edge: .leading) { receiveButton(for: item).tint(Color.zazuna.income) }
            .swipeActions(edge: .trailing, allowsFullSwipe: false) { skipButton(for: item).tint(Color.zazuna.warning) }
            .contextMenu { expectedMenu(for: item) }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private func expectedMenu(for item: ExpectedItem) -> some View {
        receiveButton(for: item)
        
        Button(action: { vm.openReceipt(item) }) {
            IconLabel(title: vm.receiptTitle, image: Image.system.edit)
        }
        
        Button(action: { vm.showPlan(of: item) }) {
            IconLabel(title: vm.planTitle, image: Image.system.recurring)
        }
        
        skipButton(for: item)
    }
    
    private func receiveButton(for item: ExpectedItem) -> some View {
        Button(action: { receive(item) }) {
            IconLabel(title: vm.markTitle, image: Image.system.paid)
        }
    }
    
    private func skipButton(for item: ExpectedItem) -> some View {
        Button(action: { skip(item) }) {
            IconLabel(title: vm.skipTitle, image: Image.system.skip)
        }
    }
    
    private func planRow(_ item: IncomePlanItem) -> some View {
        Button(action: { vm.planActions.show(item.plan) }) {
            IncomePlanRow(item: item)
                .rowPadding()
        }
        .swipeActions(edge: .trailing) { deleteButton(for: item.plan).tint(Color.zazuna.destructive) }
        .swipeActions(edge: .leading, allowsFullSwipe: false) { activityButton(for: item.plan).tint(Color.zazuna.warning) }
        .contextMenu { planMenu(for: item.plan) }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private func planMenu(for plan: IncomePlan) -> some View {
        Button(action: { vm.planActions.edit(plan) }) {
            IconLabel(title: vm.editTitle, image: Image.system.edit)
        }
        
        activityButton(for: plan)
        deleteButton(for: plan, role: .destructive)
    }
    
    private func activityButton(for plan: IncomePlan) -> some View {
        Button(action: { animate { vm.planActions.toggleActivity(of: plan) } }) {
            IconLabel(title: vm.planActions.activityTitle(for: plan), image: Image.system.activity(isActive: !plan.isArchived))
        }
    }
    
    private func deleteButton(for plan: IncomePlan, role: ButtonRole? = nil) -> some View {
        Button(role: role, action: { vm.planActions.requestDelete(plan) }) {
            IconLabel(title: vm.planActions.deletion.title, image: Image.system.trash)
        }
    }
}

// MARK: - Logic
extension IncomeView {
    private func receive(_ item: ExpectedItem) {
        animate { vm.receive(item) }
    }
    
    private func skip(_ item: ExpectedItem) {
        animate { vm.skip(item) }
    }
    
    private func animate(_ change: () -> Void) {
        withAnimation(.zazuna(reduceMotion: reduceMotion), change)
    }
    
    private func showPaused(with proxy: ScrollViewProxy) {
        guard let id = vm.revealPaused() else { return }
        
        Task { @MainActor in
            withAnimation(.zazuna(reduceMotion: reduceMotion)) { proxy.scrollTo(id, anchor: .top) }
        }
    }
}
