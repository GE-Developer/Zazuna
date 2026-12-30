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
    @State private var cascade = CascadeClock()
    
    var body: some View {
        content
            .rootTitle(vm.title)
            .toolbar { toolbar }
            .actionAlerts(vm.actions)
            .spendJournal(vm.journal, query: vm.journalQuery)
            .paymentDetails(vm.actions)
            .paymentEditor(vm.actions)
            .navigationDestination(isPresented: Bindable(vm.journal).isShowingComparison) { comparison }
            .closableSheet(isPresented: $vm.isShowingCalculation, closeTitle: vm.titles.close) { TotalCalculationView(scope: .payments) }
            .onDayChange { vm.refreshToday() }
            .onChange(of: vm.router.paymentToOpen, initial: true) { vm.openRequestedPayment() }
            .onChange(of: vm.router.isOpeningSpends, initial: true) { vm.openRequestedSpends() }
            .onChange(of: vm.segment) { vm.clearFocus() }
            .onChange(of: vm.search.isActive) { vm.clearFocus() }
            .onChange(of: vm.shares) { vm.keepFocus() }
            .onChange(of: vm.journal.shares) { vm.keepFocus() }
            .onChange(of: vm.lastAddedPayment) { vm.revealLastAdded() }
            .task(id: vm.highlightedID) { await vm.fadeHighlight() }
            .task(id: vm.moveSettler.moves) { await vm.moveSettler.settle() }
    }
}

// MARK: - Builder
extension PaymentsView {
    private var content: some View {
        ScrollViewReader { list($0) }
    }
    
    private func list(_ proxy: ScrollViewProxy) -> some View {
        let sections = vm.sections
        let lockedItems = vm.lockedItems
        
        return List {
            ControlSection {
                SegmentedPicker(title: vm.titles.segment, values: PaymentsSegment.allCases, selection: $vm.segment, label: { $0.title })
            } content: {
                header(proxy)
            }
            
            switch vm.segment {
            case .subscriptions, .bills: payments(sections, lockedItems: lockedItems)
            case .spends: SpendJournal(vm: vm.journal, query: vm.journalQuery)
            }
        }
        .searchOnDemand(vm.search, prompt: vm.titles.search)
        .compactTopMargin()
        .listScreenStyle(glow: Color.zazuna.glow)
        .cascade(cascade, key: vm.segment)
        .onChange(of: vm.actions.toggleCount) { reveal(vm.actions.toggledID, with: proxy) }
    }
    
    @ViewBuilder
    private func header(_ proxy: ScrollViewProxy) -> some View {
        if let header = vm.header {
            CostHeader(title: header.title, amount: header.amount, shares: header.shares, focus: header.focus) {
                caption(header)
            } footer: {
                CostFooter(notes: header.notes) {
                    if let pausedText = vm.pausedText {
                        FooterLink(title: pausedText, hint: vm.pausedHint) {
                            showPaused(with: proxy)
                        }
                    }
                }
            }
        }
    }
    
    @ViewBuilder
    private func caption(_ header: HeaderContent) -> some View {
        if vm.kind == nil {
            CaptionButton(title: header.title, hint: vm.journal.monthHint, action: { vm.journal.showMonths() })
        } else {
            CaptionButton(title: header.title, hint: vm.costHint, action: { vm.showCalculation() })
        }
    }
    
    @ViewBuilder
    private func payments(_ sections: [PaymentSection], lockedItems: [PaymentItem]) -> some View {
        if vm.hasPayments {
            ForEach(sections) { section($0) }
            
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
        EmptyStateView(image: Image.system.search, title: vm.titles.noResults, message: vm.noResultsMessage)
        
        if let otherResultsText = vm.otherResultsText {
            LinkButton(title: otherResultsText, action: { vm.showOtherResults() })
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.zazuna.clear)
        }
    }
    
    private func locked(_ items: [PaymentItem]) -> some View {
        LockedSection(
            kind: .payments,
            items: items,
            deleteTitle: vm.actions.deletion.title,
            unlock: { vm.router.unlock() },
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
            action: { vm.add() }
        )
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            SettingsButton(title: vm.titles.settings)
        }
        
        if vm.kind != nil, vm.hasPayments {
            ToolbarItem(placement: .topBarTrailing) {
                sortMenu
            }
        }
        
        SearchToolbarButton(title: vm.titles.search, isAvailable: vm.hasSearch && !vm.search.isShown, action: { vm.search.show() })
        
        ToolbarItem(placement: .primaryAction) {
            AddButton(title: vm.addTitle, action: { vm.add() })
        }
    }
    
    private var sortMenu: some View {
        Menu {
            Toggle(vm.groupTitle, isOn: $vm.isGrouped)
            
            OptionPicker(title: vm.sortTitle, values: PaymentSort.allCases, selection: $vm.sort, label: { $0.title })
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
                .cascadeRow()
                .moveDisabled(!vm.canReorder)
            }
            .onMove { vm.move(from: $0, to: $1, in: section) }
        } header: {
            if !section.title.isEmpty {
                sectionTitle(section)
            }
        }
        .id(vm.moveSettler.revision)
    }
    
    private func sectionTitle(_ section: PaymentSection) -> some View {
        HStack(spacing: Metrics.spaceS) {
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
        
        proxy.reveal(id, anchor: .center, animation: .zazuna(reduceMotion: reduceMotion))
        vm.highlightedID = id
    }
    
    private func showPaused(with proxy: ScrollViewProxy) {
        guard let id = vm.revealPaused() else { return }
        
        proxy.reveal(id, anchor: .top, animation: .zazuna(reduceMotion: reduceMotion))
    }
}
