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
    @State private var cascade = CascadeClock()
    
    var body: some View {
        content
            .rootTitle(vm.title)
            .toolbar { toolbar }
            .spendJournal(vm.journal, query: vm.journalQuery)
            .actionAlerts(vm.planActions)
            .actionAlerts(vm.goals.actions)
            .incomePlanDetails(vm.planActions)
            .goalDetails(vm.goals.actions)
            .closableSheet(isPresented: $vm.isShowingCalculation, closeTitle: vm.titles.close) { TotalCalculationView(scope: .income) }
            .onDayChange { vm.refreshToday() }
            .onChange(of: vm.segment) { vm.segmentChanged() }
            .onChange(of: vm.search.isActive) { vm.clearFocus() }
            .onChange(of: vm.shares) { vm.keepFocus() }
            .onChange(of: vm.journal.shares) { vm.keepFocus() }
            .onChange(of: vm.goals.shares) { vm.keepFocus() }
            .onChange(of: vm.goals.lastAddedGoal) { vm.goals.revealLastAdded() }
            .onChange(of: vm.lastAddedPlan) { vm.revealLastAddedPlan() }
    }
}

// MARK: - Builder
extension IncomeView {
    private var content: some View {
        ScrollViewReader { list($0) }
    }
    
    private func list(_ proxy: ScrollViewProxy) -> some View {
        let expected = vm.segment == .recurring ? vm.expectedItems : []
        
        return List {
            ControlSection {
                SegmentedPicker(title: vm.titles.segment, values: IncomeSegment.allCases, selection: $vm.segment, label: { $0.title })
            } content: {
                header(proxy)
            }
            
            switch vm.segment {
            case .recurring: plans(expected)
            case .oneTime: SpendJournal(vm: vm.journal, query: vm.journalQuery)
            case .goals: GoalList(vm: vm.goals)
            }
        }
        .searchOnDemand(vm.search, prompt: vm.titles.search)
        .compactTopMargin()
        .listScreenStyle(glow: Color.zazuna.glow)
        .cascade(cascade, key: vm.segment)
    }
    
    @ViewBuilder
    private func header(_ proxy: ScrollViewProxy) -> some View {
        if let header = vm.header {
            CostHeader(title: header.title, amount: header.amount, shares: header.shares, focus: header.focus) {
                caption(header)
            } footer: {
                CostFooter(notes: header.notes) {
                    footerLink(proxy)
                }
            }
        }
    }
    
    @ViewBuilder
    private func caption(_ header: HeaderContent) -> some View {
        switch vm.segment {
        case .recurring: CaptionButton(title: header.title, hint: vm.costHint, action: { vm.showCalculation() })
        case .oneTime: CaptionButton(title: header.title, hint: vm.journal.monthHint, action: { vm.journal.showMonths() })
        case .goals: CostCaption(title: vm.goals.captionText).fitsOneLine().capsuleBackground(Color.zazuna.clear)
        }
    }
    
    @ViewBuilder
    private func footerLink(_ proxy: ScrollViewProxy) -> some View {
        if vm.segment == .goals, let needText = vm.goals.needText {
            Text(needText)
        } else if let pausedText = vm.pausedText {
            FooterLink(title: pausedText, hint: vm.pausedHint) {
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
                CardRows(items: items) { expectedRow($0) }
            } header: {
                SectionTitle(title: vm.expectedTitle)
            }
        }
    }
    
    @ViewBuilder
    private func planSection(_ items: [IncomePlanItem], title: String) -> some View {
        if !items.isEmpty {
            Section {
                CardRows(items: items) { planRow($0) }
            } header: {
                SectionTitle(title: title)
            }
        }
    }
    
    private var plansEmptyState: some View {
        EmptyStateView(title: vm.emptyTitle, message: vm.emptyMessage, actionTitle: vm.addTitle, action: { vm.addPlan() })
    }
    
    private var noResults: some View {
        EmptyStateView(image: Image.system.search, title: vm.titles.noResults, message: vm.noResultsMessage)
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            SettingsButton(title: vm.titles.settings)
        }
        
        SearchToolbarButton(title: vm.titles.search, isAvailable: vm.hasSearch && !vm.search.isShown, action: { vm.search.show() })
        
        ToolbarItem(placement: .primaryAction) {
            AddButton(title: vm.addTitle, action: { vm.add() })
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
    }
    
    @ViewBuilder
    private func expectedMenu(for item: ExpectedItem) -> some View {
        receiveButton(for: item)
        IconButton(title: vm.receiptTitle, image: Image.system.edit, action: { vm.openReceipt(item) })
        IconButton(title: vm.planTitle, image: Image.system.recurring, action: { vm.showPlan(of: item) })
        skipButton(for: item)
    }
    
    private func receiveButton(for item: ExpectedItem) -> some View {
        IconButton(title: vm.markTitle, image: Image.system.paid, action: { receive(item) })
    }
    
    private func skipButton(for item: ExpectedItem) -> some View {
        IconButton(title: vm.skipTitle, image: Image.system.skip, action: { skip(item) })
    }
    
    private func planRow(_ item: IncomePlanItem) -> some View {
        ActionRow(
            deleteTitle: vm.planActions.deletion.title,
            open: { vm.planActions.show(item.plan) },
            delete: { vm.planActions.requestDelete(item.plan) }
        ) {
            IncomePlanRow(item: item)
        } menu: {
            IconButton(title: vm.titles.edit, image: Image.system.edit, action: { vm.planActions.edit(item.plan) })
            activityButton(for: item.plan)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) { activityButton(for: item.plan).tint(Color.zazuna.warning) }
    }
    
    private func activityButton(for plan: IncomePlan) -> some View {
        IconButton(
            title: plan.activityTitle,
            image: Image.system.activity(isActive: !plan.isArchived),
            action: { animate { vm.planActions.toggleActivity(of: plan) } }
        )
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
        
        proxy.reveal(id, anchor: .top, animation: .zazuna(reduceMotion: reduceMotion))
    }
}
