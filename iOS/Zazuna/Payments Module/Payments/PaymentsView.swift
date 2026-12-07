//
//  PaymentsView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PaymentsView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var vm = PaymentsViewModel()
    
    var body: some View {
        content
            .rootTitle(vm.title)
            .toolbar { toolbar }
            .paymentAlerts(vm.actions)
            .spendAlerts(vm.journal.actions)
            .paymentDetails(vm.actions)
            .paymentEditor(vm.actions)
            .spendDetails(vm.journal.actions)
            .navigationDestination(isPresented: Bindable(vm.journal).isShowingComparison) { comparison }
            .closableSheet(isPresented: $vm.isShowingCalculation, closeTitle: vm.closeTitle) { TotalCalculationView(scope: .payments) }
            .closableSheet(isPresented: Bindable(vm.journal).isShowingMonths, closeTitle: vm.closeTitle) { JournalMonthsView(vm: vm.journal) }
            .onDayChange(perform: vm.refreshToday)
            .onChange(of: vm.router.paymentToOpen, initial: true) { vm.openRequestedPayment() }
            .onChange(of: vm.router.isOpeningSpends, initial: true) { vm.openRequestedSpends() }
            .onChange(of: vm.journal.saveCount) { withTransaction(Transaction(animation: nil)) { vm.journal.showLastSaved() } }
            .onChange(of: vm.segment) { vm.clearFocus() }
            .onChange(of: vm.isSearchActive) { vm.clearFocus() }
            .onChange(of: vm.shares) { vm.keepFocus() }
            .onChange(of: vm.journal.shares) { vm.keepFocus() }
            .onChange(of: vm.lastAddedPayment) { vm.revealLastAdded() }
            .onChange(of: vm.journal.lastAddedSpend) { vm.journal.revealLastAdded() }
            .task(id: vm.highlightedID) { await vm.fadeHighlight() }
    }
}

// MARK: - Builder
extension PaymentsView {
    private var content: some View {
        ScrollViewReader(content: list)
    }
    
    private func list(_ proxy: ScrollViewProxy) -> some View {
        let sections = vm.sections
        let lockedItems = vm.lockedItems
        
        return List {
            Section {
                segmentPicker
                header(proxy)
            }
            
            switch vm.segment {
            case .subscriptions, .bills: payments(sections, lockedItems: lockedItems)
            case .spends: SpendJournal(vm: vm.journal, query: vm.query)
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
        .onChange(of: vm.actions.toggleCount) { reveal(vm.actions.toggledID, with: proxy) }
    }
    
    private var segmentPicker: some View {
        SegmentedPicker(
            title: vm.segmentTitle,
            values: PaymentsSegment.allCases,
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
                    if let pausedText = vm.pausedText {
                        FooterLink(title: pausedText, image: Image.system.expand, hint: vm.pausedHint) {
                            showPaused(with: proxy)
                        }
                    }
                }
            }
        }
    }
    
    @ViewBuilder
    private var caption: some View {
        if vm.kind == nil {
            CaptionButton(title: vm.headerTitle, hint: vm.journal.monthHint, action: vm.journal.showMonths)
        } else {
            CaptionButton(title: vm.headerTitle, hint: vm.costHint, action: vm.showCalculation)
        }
    }
    
    @ViewBuilder
    private func payments(_ sections: [PaymentSection], lockedItems: [PaymentItem]) -> some View {
        if vm.hasPayments {
            ForEach(sections, content: section)
            
            if vm.hasNoResults {
                noResults
            }
        } else if lockedItems.isEmpty {
            emptyState
        }
        
        locked(lockedItems)
    }
    
    @ViewBuilder
    private var noResults: some View {
        EmptyStateView(image: Image.system.search, title: vm.noResultsTitle, message: vm.noResultsMessage)
            .listRowBackground(Color.zazuna.clear)
        
        if let otherResultsText = vm.otherResultsText {
            LinkButton(title: otherResultsText, action: vm.showOtherResults)
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.zazuna.clear)
        }
    }
    
    private func locked(_ items: [PaymentItem]) -> some View {
        LockedSection(
            kind: .payments,
            items: items,
            deleteTitle: vm.actions.deletion.title,
            unlock: vm.router.unlock,
            delete: { vm.actions.requestDelete($0.payment) }
        ) {
            PaymentRow(item: $0)
        }
    }
    
    private var comparison: some View {
        NavigationLazyView(MonthComparisonView(month: vm.journal.month))
    }
    
    private var emptyState: some View {
        EmptyStateView(
            title: vm.emptyTitle,
            message: vm.emptyMessage,
            actionTitle: vm.addTitle,
            action: vm.add
        )
        .listRowBackground(Color.zazuna.clear)
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            SettingsButton(title: vm.settingsTitle)
        }
        
        if vm.kind != nil, vm.hasPayments {
            ToolbarItem(placement: .topBarTrailing) {
                sortMenu
            }
        }
        
        SearchToolbarButton(title: vm.searchPrompt, isAvailable: vm.hasSearch && !vm.isSearchShown, action: vm.showSearch)
        
        ToolbarItem(placement: .primaryAction) {
            AddButton(title: vm.addTitle, action: vm.add)
        }
    }
    
    private var sortMenu: some View {
        Menu {
            Toggle(vm.groupTitle, isOn: $vm.isGrouped)
            
            Picker(vm.sortTitle, selection: $vm.sort) {
                ForEach(PaymentSort.allCases) { sort in
                    Text(sort.title).tag(sort)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            IconLabel(title: vm.sortTitle, image: Image.system.sort)
        }
        .accessibilityValue(vm.sort.title)
    }
    
    private func section(_ section: PaymentSection) -> some View {
        Section {
            ForEach(section.items) { item in
                SwipeablePaymentRow(
                    item: item,
                    actions: vm.actions,
                    isHighlighted: item.id == vm.highlightedID,
                    position: RowPosition(of: item, in: section.items)
                )
                    .moveDisabled(!vm.canReorder)
            }
            .onMove { vm.move(from: $0, to: $1, in: section) }
        } header: {
            if !section.title.isEmpty {
                sectionTitle(section)
            }
        }
    }
    
    private func sectionTitle(_ section: PaymentSection) -> some View {
        HStack(spacing: 8) {
            if let color = section.color {
                ShareDot(color: color)
            }
            
            SectionTitle(title: section.title)
        }
    }
}

// MARK: - Logic
extension PaymentsView {
    private func reveal(_ id: UUID?, with proxy: ScrollViewProxy) {
        guard let id else { return }
        
        Task { @MainActor in
            withAnimation(.zazuna(reduceMotion: reduceMotion)) { proxy.scrollTo(id, anchor: .center) }
        }
        
        vm.highlightedID = id
    }
    
    private func showPaused(with proxy: ScrollViewProxy) {
        guard let id = vm.revealPaused() else { return }
        
        Task { @MainActor in
            withAnimation(.zazuna(reduceMotion: reduceMotion)) { proxy.scrollTo(id, anchor: .top) }
        }
    }
}
