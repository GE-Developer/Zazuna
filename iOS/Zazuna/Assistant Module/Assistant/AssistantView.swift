//
//  AssistantView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AssistantView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var vm: AssistantViewModel
    @State private var isAwayFromLatest = false
    
    private let latestDistance: CGFloat = 150
    
    init(entry: AssistantEntry?) {
        _vm = State(initialValue: AssistantViewModel(entry: entry))
    }
    
    init(route: ChatRoute) {
        _vm = State(initialValue: AssistantViewModel(route: route))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .navigationDestination(isPresented: $vm.isShowingChats) { chats }
            .chatDetails($vm.openedChat)
            .recordDetails($vm.openedRecords)
            .sheet(item: $vm.formRequest, onDismiss: { vm.formClosed() }) { RecordFormView(form: $0.form, onSave: { vm.formSaved() }) }
            .closableSheet(isPresented: $vm.isShowingBalance, closeTitle: vm.titles.close) { BalanceView() }
            .categoriesSheet(isPresented: $vm.isShowingCategories, kind: vm.categoriesKind) { _ in }
            .confirmAlert(
                vm.deletionTitle,
                isPresented: $vm.isShowingDeletion,
                actionTitle: vm.deletionActionTitle,
                cancelTitle: vm.titles.cancel,
                message: vm.deletionMessage
            ) {
                vm.confirmDeletion()
            }
            .confirmAlert(
                vm.chatDeletionTitle,
                isPresented: $vm.isShowingChatDeletion,
                actionTitle: vm.titles.delete,
                cancelTitle: vm.titles.cancel,
                message: vm.chatDeletionMessage
            ) {
                vm.deleteChat()
            }
            .closeWhenDeleted(vm.isDeleted)
            .aiConsent(vm.consent)
            .changeErrorAlert(vm.writer.changes)
            .spendDetails(vm.writer.spends)
            .paymentDetails(vm.writer.payments)
            .paymentEditor(vm.writer.payments)
            .incomePlanDetails(vm.writer.plans)
            .goalDetails(vm.writer.goals)
            .debtDetails(vm.writer.debts)
            .assetDetails(vm.writer.assets)
            .entryDetails(vm.writer.entries)
            .onAppear { vm.appeared() }
            .onDisappear { vm.disappeared() }
            .onDayChange { vm.refreshToday() }
            .onChange(of: vm.arrival) { _, arrival in announce(arrival) }
            .onChange(of: vm.isAnswering) { wasAnswering, isAnswering in
                if wasAnswering, !isAnswering {
                    vm.answerEnded()
                }
            }
            .task(id: vm.transcriptKey) { await vm.loadTranscript() }
            .task(id: vm.chatsKey) { await vm.loadChats() }
            .task(id: vm.startersKey) { await vm.loadStarters() }
    }
}

// MARK: - Builder
extension AssistantView {
    private var content: some View {
        ScrollViewReader { proxy in
            composed(transcript(proxy))
        }
    }
    
    private func transcript(_ proxy: ScrollViewProxy) -> some View {
        let revision = vm.itemRevision
        
        return List {
            if vm.isEmptyChat {
                EmptyChatView(vm: vm)
            } else {
                ForEach(vm.shownMessages) { message in
                    MessageRow(vm: vm, message: message, revision: revision)
                        .id(message.id)
                        .clearRow(top: vm.gap(before: message), side: Metrics.listMargin)
                        .transition(.opacity)
                }
                
                trailingRow
            }
        }
        .listStyle(.plain)
        .environment(\.defaultMinListRowHeight, 0)
        .compactTopMargin()
        .contentMargins(.bottom, Metrics.spaceM, for: .scrollContent)
        .defaultScrollAnchor(.bottom, for: .initialOffset)
        .defaultScrollAnchor(vm.isEmptyChat ? .bottom : .top, for: .alignment)
        .scrollDismissesKeyboard(.interactively)
        .animation(.enter, value: vm.arrivalCount)
        .listScreenStyle(width: Metrics.chatWidth)
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentSize.height + geometry.contentInsets.bottom - geometry.contentOffset.y - geometry.containerSize.height > latestDistance
        } action: { _, isAway in
            isAwayFromLatest = isAway
        }
        .overlay(alignment: .bottom) { scrollButton(proxy).animation(.feedback, value: isAwayFromLatest) }
        .onChange(of: vm.latestRequest) { scrollToLatest(with: proxy, animation: nil) }
        .onChange(of: vm.followKey) { scrollToQuestion(with: proxy) }
        .onScrollPhaseChange { _, phase in
            if phase == .interacting {
                vm.stopFollowing()
            }
        }
    }
    
    @ViewBuilder
    private var trailingRow: some View {
        if let status = vm.statusTitle {
            TurnStatusRow(title: status)
                .id(vm.statusID)
                .clearRow(top: vm.trailingGap, side: Metrics.listMargin)
                .transition(.opacity)
        } else if !vm.followUps.isEmpty {
            FollowUpChips(items: vm.followUps, title: { $0.title }, isEnabled: { vm.isEnabled($0) }, select: { vm.follow($0) })
                .id(vm.endID)
                .clearRow(top: vm.trailingGap, side: Metrics.listMargin)
        }
    }
    
    @ViewBuilder
    private func scrollButton(_ proxy: ScrollViewProxy) -> some View {
        if isAwayFromLatest, !vm.isEmptyChat {
            ScrollToLatestButton(title: vm.scrollTitle, action: { scrollToLatest(with: proxy, animation: .zazuna(reduceMotion: reduceMotion)) })
                .padding(.bottom, Metrics.spaceS)
                .transition(.opacity)
        }
    }
    
    @ViewBuilder
    private func composed(_ list: some View) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            list
                .scrollEdgeEffectStyle(.soft, for: .bottom)
                .safeAreaBar(edge: .bottom) { AssistantComposer(vm: vm) }
        } else {
            list.safeAreaInset(edge: .bottom, spacing: 0) { composerBar }
        }
        #else
        list.safeAreaInset(edge: .bottom, spacing: 0) { composerBar }
        #endif
    }
    
    private var composerBar: some View {
        AssistantComposer(vm: vm)
            .background(.bar)
    }
    
    private var chats: some View {
        NavigationLazyView(ChatsView(openChatID: vm.chatID))
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if !vm.isPushed {
            ToolbarItem(placement: .cancellationAction) {
                CloseButton(title: vm.titles.close)
            }
        }
        
        if vm.showsChats {
            ToolbarItem(placement: .topBarTrailing) {
                IconButton(title: vm.chatsTitle, image: Image.system.chats, action: { vm.openChats() })
            }
        }
        
        if !vm.isEmptyChat {
            ToolbarItem(placement: .topBarTrailing) {
                MoreMenu(titles: vm.titles, delete: { vm.requestChatDeletion() }) {
                    IconButton(title: vm.newChatTitle, image: Image.system.newChat, action: { vm.newChat() })
                }
            }
        }
    }
}

// MARK: - Logic
extension AssistantView {
    private func scrollToLatest(with proxy: ScrollViewProxy, animation: Animation?) {
        guard let id = vm.bottomID else { return }
        vm.stopFollowing()
        
        withAnimation(animation) {
            proxy.scrollTo(id, anchor: .bottom)
        }
    }
    
    private func scrollToQuestion(with proxy: ScrollViewProxy) {
        guard let id = vm.sentQuestionID else { return }
        
        withAnimation(.zazuna(reduceMotion: reduceMotion)) {
            proxy.scrollTo(id, anchor: .top)
        }
    }
    
    private func announce(_ arrival: AssistantArrival?) {
        guard let arrival, let text = vm.announcement(for: arrival) else { return }
        AccessibilityNotification.Announcement(text).post()
    }
}
