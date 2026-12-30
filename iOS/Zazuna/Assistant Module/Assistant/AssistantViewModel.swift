//
//  AssistantViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AssistantViewModel {
    @ObservationIgnored private var itemCache: [UUID: (message: AssistantMessage, revision: Int, item: MessageItem?)] = [:]
    @ObservationIgnored private var appearances: [UUID: Date] = [:]
    @ObservationIgnored private var lastRevision = 0
    
    var openedChat: ChatRoute?
    var openedRecords: RecordsRoute?
    var formRequest: FormRequest?
    var isShowingDeletion = false
    var isShowingChatDeletion = false
    var isShowingChats = false
    var isShowingBalance = false
    var isShowingCategories = false
    
    var text: String {
        get { composer.text }
        set { composer.text = newValue }
    }
    
    var title: String {
        chats.first { $0.id == chatID }?.title ?? L10n("Assistant.title")
    }
    
    var chatsTitle: String {
        L10n("Assistant.chats")
    }
    
    var newChatTitle: String {
        L10n("Assistant.newChat")
    }
    
    var recentTitle: String {
        L10n("Assistant.recent")
    }
    
    var placeholder: String {
        L10n("Assistant.placeholder")
    }
    
    var sendTitle: String {
        L10n("Chat.send")
    }
    
    var stopTitle: String {
        L10n("Chat.stop")
    }
    
    var scrollTitle: String {
        L10n("Assistant.scrollToLatest")
    }
    
    var ultraTitle: String {
        L10n("AI.getUltra")
    }
    
    var premiumTitle: String {
        L10n("Assistant.getPremium")
    }
    
    var updateTitle: String {
        L10n("Sync.Update.action")
    }
    
    var chatID: UUID? {
        composer.chatID
    }
    
    var canPost: Bool {
        composer.canPost
    }
    
    var isAnswering: Bool {
        composer.isAnswering
    }
    
    var canRun: Bool {
        !isStarting && !isAnswering && !composer.isFull
    }
    
    var isEmptyChat: Bool {
        chatID == nil
    }
    
    var showsChats: Bool {
        !isPushed && store.hasChats()
    }
    
    var disclaimer: String {
        L10n("Assistant.disclaimer")
    }
    
    var replyStarters: [StarterItem] {
        composer.isFull ? [] : Array(starters.prefix(replyStarterCount))
    }
    
    var statusTitle: String? {
        guard let turn = manager.turn, turn.isLive || isSettling(turn), turn.chatID == chatID, positions[turn.questionID] != nil else { return nil }
        guard !turn.isStill else { return L10n("Assistant.still") }
        
        return switch turn.status {
        case .reading: L10n("Assistant.reading")
        case .searching: L10n("AI.reading.chat")
        case .writing: L10n("Assistant.writing")
        case .writingReview: L10n("Assistant.writingReview")
        }
    }
    
    var followUps: [FollowUpItem] {
        composer.isFull || isAnswering ? [] : suggestions.followUps(in: messages)
    }
    
    var itemRevision: Int {
        revisionCache.value(for: itemKey) {
            lastRevision += 1
            return lastRevision
        }
    }
    
    var bottomID: UUID? {
        guard statusTitle == nil else { return statusID }
        return followUps.isEmpty ? shownMessages.last?.id : endID
    }
    
    var trailingGap: CGFloat {
        shownMessages.last.map { gap(after: $0) } ?? 0
    }
    
    var followKey: [AnyHashable] {
        [sentQuestionID, arrivalCount, isAnswering]
    }
    
    var arrival: AssistantArrival? {
        guard let arrival = manager.lastArrival, arrival.id != ignoredArrival, arrival.chatID == chatID, positions[arrival.messageID] != nil else { return nil }
        return arrival
    }
    
    var deletionTitle: String {
        pendingDeletion?.title ?? titles.delete
    }
    
    var deletionActionTitle: String {
        pendingDeletion?.actionTitle ?? titles.delete
    }
    
    var deletionMessage: String? {
        pendingDeletion?.message
    }
    
    var chatDeletionTitle: String {
        L10n("Assistant.delete.question")
    }
    
    var chatDeletionMessage: String {
        String(format: L10n("Assistant.delete.message"), title)
    }
    
    var storeURL: URL? {
        AppLink.appStore.url
    }
    
    var transcriptKey: [AnyHashable] {
        [chatID, store.revision]
    }
    
    var chatsKey: [AnyHashable] {
        [store.revision, Calendar.zazuna.dayString(from: today), languages.currentLanguageID]
    }
    
    var startersKey: [AnyHashable] {
        [
            spends.revision,
            incomes.revision,
            payments.revision,
            plans.revision,
            categories.revision,
            goals.revision,
            debts.revision,
            assets.revision,
            currency.snapshot,
            purchases.isPremium,
            Calendar.zazuna.dayString(from: today),
            languages.currentLanguageID
        ]
    }
    
    private(set) var shownMessages: [AssistantMessage] = []
    private(set) var recent: [ChatRowItem] = []
    private(set) var starters: [StarterItem] = []
    private(set) var categoriesKind = CategoryKind.spending
    private(set) var latestRequest = 0
    private(set) var sentQuestionID: UUID?
    private(set) var questionCount = 0
    private(set) var isDeleted = false
    private(set) var arrivalCount = 0
    private(set) var today = AppDependencies.now
    
    private var chats: [ChatSummary] = []
    private var messages: [AssistantMessage] = []
    private var positions: [UUID: Int] = [:]
    private var pendingDeletion: PendingDeletion?
    private var openedForm: FormRequest?
    private var ignoredArrival: UUID?
    private var isFormSaved = false
    private var awaitsQuestion = false
    private var previousQuestion: UUID?
    private var settledTurnID: UUID?
    private var isStarting = false
    private var loadedKey: [AnyHashable]?
    private var chatsLoadedKey: [AnyHashable]?
    private var startersLoadedKey: [AnyHashable]?
    
    private var itemKey: [AnyHashable] {
        CardItemFactory.key + [languages.currentLanguageID, Calendar.zazuna.dayString(from: today)]
    }
    
    private var itemFactory: AssistantItemFactory {
        AssistantItemFactory(writer: writer, locale: languages.locale, calendar: .zazuna, now: today, ops: { self.ops })
    }
    
    private var ops: CardOpFactory {
        opsCache.value(for: itemKey) { CardOpFactory(calendar: .zazuna, now: today) }
    }
    
    private var suggestions: SuggestionFactory {
        SuggestionFactory(locale: languages.locale, calendar: .zazuna, today: today, ops: { self.ops })
    }
    
    private var failures: [UUID: TurnFailureItem] {
        guard let chatID else { return [:] }
        
        let live = manager.turn.flatMap { $0.isLive ? $0.questionID : nil }
        let canPost = self.canPost
        let key: [AnyHashable] = (loadedKey ?? []) + [store.revision, live, purchases.isPremium, purchases.canPurchase, canPost, languages.currentLanguageID]
        return failureCache.value(for: key) {
            TurnFailureFactory(isPremium: purchases.isPremium, canPurchase: purchases.canPurchase, canPost: canPost, isBusy: live != nil, status: composer.status)
                .items(for: store.turns(of: chatID).filter { $0.id != live }, in: messages)
        }
    }
    
    let consent = AIConsentViewModel()
    let composer: AssistantComposerModel
    let writer: CardWriter
    let statusID = UUID()
    let endID = UUID()
    let titles = CommonTitles()
    let isPushed: Bool
    
    private let entry: AssistantEntry?
    private let navigator: AssistantNavigator
    private let manager: AssistantManager
    private let reader = RecordReader()
    private let store = AssistantStore.shared
    private let ai = AIManager.shared
    private let router = AppRouter.shared
    private let purchases = PurchaseManager.shared
    private let languages = LanguageManager.shared
    private let profile = ProfileManager.shared
    private let haptics = HapticsManager.shared
    private let reminders = ReminderManager.shared
    private let categories = CategoryStore.shared
    private let spends = SpendStore.shared
    private let incomes = SpendStore.incomes
    private let payments = PaymentStore.shared
    private let plans = IncomePlanStore.shared
    private let goals = GoalStore.shared
    private let debts = DebtStore.shared
    private let assets = AssetStore.shared
    private let currency = CurrencyManager.shared
    private let failureCache = KeyedCache<[UUID: TurnFailureItem]>()
    private let opsCache = KeyedCache<CardOpFactory>()
    private let revisionCache = KeyedCache<Int>()
    private let recentLimit = 3
    private let replyStarterCount = 2
    
    init(entry: AssistantEntry?, route: ChatRoute?, manager: AssistantManager, applySetting: @escaping @MainActor (SettingKey, String) -> Bool) {
        let writer = CardWriter(applySetting: applySetting)
        self.entry = entry
        self.manager = manager
        isPushed = route != nil
        composer = AssistantComposerModel(chatID: route?.chatID, manager: manager)
        self.writer = writer
        navigator = AssistantNavigator(writer: writer)
        ignoredArrival = manager.lastArrival?.id
    }
}

// MARK: - Screen
extension AssistantViewModel {
    func appeared() {
        manager.visibleChatID = chatID
        ai.refreshQuota()
        
        if let chatID {
            manager.markSeen(chatID)
        }
    }
    
    func disappeared() {
        guard manager.visibleChatID == chatID else { return }
        manager.visibleChatID = nil
    }
    
    func refreshToday() {
        today = AppDependencies.now
    }
    
    func stopFollowing() {
        sentQuestionID = nil
    }
    
    func openChat(_ id: UUID) {
        openedChat = ChatRoute(chatID: id)
    }
    
    func newChat() {
        openedChat = ChatRoute(chatID: nil)
    }
    
    func openChats() {
        isShowingChats = true
    }
    
    func requestChatDeletion() {
        haptics.play(.warning)
        isShowingChatDeletion = true
    }
    
    func deleteChat() {
        guard let chatID else { return }
        Task { await writer.changes.run { try await manager.deleteChat(chatID) } }
    }
    
    func openPremium() {
        router.paywall = .ai
    }
    
    func openUltra() {
        router.paywall = .ultra
    }
    
    func greeting(at date: Date) -> String {
        DayPeriod.greeting(at: date, name: profile.name)
    }
    
    private func adopt(_ chat: UUID) {
        guard chatID == nil else { return }
        open(chat)
        ignoredArrival = nil
    }
    
    private func leaveDeletedChat() {
        guard isPushed else { return open(nil) }
        isDeleted = true
    }
    
    private func open(_ id: UUID?) {
        composer.chatID = id
        messages = []
        shownMessages = []
        positions = [:]
        loadedKey = nil
        itemCache = [:]
        appearances = [:]
        sentQuestionID = nil
        ignoredArrival = manager.lastArrival?.id
        manager.visibleChatID = id
        
        if let id {
            manager.markSeen(id)
        }
    }
}

// MARK: - Composer
extension AssistantViewModel {
    func send() {
        guard composer.hint.canSend else { return }
        withConsent { [weak self] in self?.sendText() }
    }
    
    func stop() {
        haptics.play(.light)
        manager.stop()
    }
    
    func textChanged(from old: String, to new: String) {
        guard composer.endsQuestion(from: old, to: new) else { return }
        send()
    }
    
    private func sendText() {
        guard let question = composer.take() else { return }
        ask(question, returnsText: true)
    }
    
    private func withConsent(_ action: @escaping @MainActor () -> Void) {
        guard ai.assistantAvailability == .needsConsent else { return action() }
        consent.ask(then: action)
    }
    
    private func ask(_ question: String, returnsText: Bool = false) {
        let key = composer.key
        awaitQuestion()
        haptics.play(.light)
        
        Task {
            guard let chat = await manager.send(question, to: chatID) else {
                awaitsQuestion = false
                if returnsText {
                    composer.restore(question, at: key)
                }
                return
            }
            
            adopt(chat)
        }
    }
}

// MARK: - Starters and follow-ups
extension AssistantViewModel {
    func start(_ starter: StarterItem) {
        switch starter.spec {
        case .example:
            composer.insert(starter.title)
        case .review, .assets:
            post(starter.title)
        case .context, .categoryThisMonth, .due, .debts, .goals:
            guard let op = suggestions.op(for: starter.spec) else { return }
            run(op, label: starter.title)
        }
    }
    
    func isEnabled(_ starter: StarterItem) -> Bool {
        switch starter.spec {
        case .example: true
        case .review, .assets: composer.hint(for: starter.title).canSend
        case .context, .categoryThisMonth, .due, .debts, .goals: canRun
        }
    }
    
    func isEnabled(_ item: FollowUpItem) -> Bool {
        item.op != nil || composer.hint(for: item.title).canSend
    }
    
    func follow(_ item: FollowUpItem) {
        guard let op = item.op else { return post(item.title) }
        run(op, label: item.title)
    }
    
    func post(_ question: String) {
        guard composer.hint(for: question).canSend else { return }
        withConsent { [weak self] in self?.ask(question) }
    }
    
    func run(_ op: AssistantOp, label: String) {
        guard !isStarting, !isAnswering else { return }
        isStarting = true
        awaitQuestion()
        haptics.play(.light)
        
        Task {
            defer { isStarting = false }
            guard let chat = await manager.runLocal(op, label: label, to: chatID) else {
                awaitsQuestion = false
                return
            }
            
            adopt(chat)
        }
    }
    
    private func awaitQuestion() {
        previousQuestion = messages.last { $0.payload.isQuestion }?.id
        awaitsQuestion = true
        questionCount += 1
        stopFollowing()
    }
}

// MARK: - Transcript
extension AssistantViewModel {
    func item(for message: AssistantMessage, revision: Int) -> MessageItem? {
        if let cached = itemCache[message.id], cached.message == message, cached.revision == revision { return cached.item }
        
        let item = itemFactory.item(for: message, describesReview: describesReview(message))
        itemCache[message.id] = (message, revision, item)
        return item
    }
    
    func failure(after message: AssistantMessage) -> TurnFailureItem? {
        failures[message.id]
    }
    
    func isLatest(_ message: AssistantMessage) -> Bool {
        shownMessages.last?.id == message.id
    }
    
    func gap(before message: AssistantMessage) -> CGFloat {
        guard let index = positions[message.id], let previous = messages[..<index].last(where: { $0.payload.isShown }) else { return 0 }
        return message.payload.isQuestion ? Metrics.spaceXL : gap(after: previous)
    }
    
    func gap(after message: AssistantMessage) -> CGFloat {
        message.payload.isQuestion ? Metrics.spaceM : Metrics.spaceS
    }
    
    func retry(_ failure: TurnFailureItem) {
        guard !failure.opensPaywall else { return openPremium() }
        haptics.play(.light)
        withConsent { [weak self] in self?.retry(questionID: failure.questionID) }
    }
    
    func answerEnded() {
        guard let questionID = manager.turn?.questionID, let record = store.turn(id: questionID) else { return }
        
        switch record.phase {
        case .planFailed where record.state.failure == .consentRequired:
            consent.ask { [weak self] in self?.retry(questionID: questionID) }
        case .planFailed:
            let line = composer.status.failure(AIFailure(record.state.failure ?? .unknown), canPurchase: purchases.canPurchase)
            if line.feedback == .error {
                haptics.failure()
            } else {
                haptics.play(line.feedback)
            }
        case .stepFailed:
            haptics.failure()
        case .planning, .searching, .stepping, .done, .stopped, .notAnswered:
            break
        }
    }
    
    func announcement(for arrival: AssistantArrival) -> String? {
        guard let index = positions[arrival.messageID] else { return nil }
        
        return switch item(for: messages[index], revision: itemRevision) {
        case .card(let card): card.summary
        case .words(let words): words.text
        case .reply(let reply): reply.text
        case .question, nil: nil
        }
    }
    
    private func retry(questionID: UUID) {
        settledTurnID = nil
        sentQuestionID = questionID
        manager.retry(questionID: questionID)
    }
    
    private func describesReview(_ message: AssistantMessage) -> Bool {
        guard case .answer(let answer) = message.payload else { return false }
        
        return answer.describes.compactMap { positions[$0] }.contains { index in
            guard case .review = messages[index].payload else { return false }
            return true
        }
    }
    
    private func isSettling(_ turn: AssistantTurn) -> Bool {
        turn.phase == .done && settledTurnID != turn.questionID
    }
}

// MARK: - Cards
extension AssistantViewModel {
    func cardAppeared(_ id: UUID) {
        appearances[id] = AppDependencies.now
    }
    
    func tap(_ tap: CardTap, in messageID: UUID) {
        guard let index = positions[messageID] else { return }
        
        let appearedAt = appearances[messageID] ?? .distantPast
        switch writer.tap(tap, in: messages[index], appearedAt: appearedAt, now: AppDependencies.now) {
        case .paywall:
            openPremium()
        case .form(let request):
            openedForm = request
            isFormSaved = false
            formRequest = request
        case .confirm(let deletion):
            pendingDeletion = deletion
            haptics.play(.warning)
            isShowingDeletion = true
        case .change(let change):
            apply(change)
        case .updated:
            haptics.play(.selection)
        case .ignored, .done, .already, .gone, .failed:
            break
        }
    }
    
    func rerun(_ messageID: UUID, with op: AssistantOp) {
        guard let chatID, !isAnswering else { return }
        haptics.play(.selection)
        Task { await manager.rerun(cardID: messageID, in: chatID, with: op) }
    }
    
    func confirmDeletion() {
        guard let pendingDeletion else { return }
        Task { _ = await writer.confirm(pendingDeletion) }
    }
    
    func formSaved() {
        isFormSaved = true
    }
    
    func formClosed() {
        guard let openedForm else { return }
        self.openedForm = nil
        _ = writer.formClosed(openedForm, isSaved: isFormSaved)
    }
    
    func show(_ target: TargetRef) {
        guard !reader.isLocked(target) else { return router.unlock() }
        
        switch target {
        case .category(let id): showCategories(of: id)
        case .balanceRecord: isShowingBalance = true
        default: navigator.show(target)
        }
    }
    
    func edit(_ target: TargetRef) {
        guard !reader.isLocked(target) else { return router.unlock() }
        
        switch target {
        case .category(let id): showCategories(of: id)
        default: navigator.edit(target)
        }
    }
    
    func link(_ card: LinkCard) {
        if let target = card.target {
            return show(target)
        }
        
        switch card.screen {
        case .categories?:
            categoriesKind = card.kind ?? .spending
            isShowingCategories = true
        case .balance?:
            isShowingBalance = true
        case let screen?:
            navigator.open(screen)
        case nil:
            break
        }
    }
    
    func url(of card: LinkCard) -> URL? {
        guard card.target == nil else { return nil }
        return card.screen.flatMap { navigator.url(of: $0) }
    }
    
    private func apply(_ change: PendingChange) {
        Task {
            guard await writer.apply(change), change.needsNotifications else { return }
            _ = await reminders.requestAuthorization()
        }
    }
    
    private func showCategories(of id: UUID) {
        categoriesKind = categories.category(id: id)?.kind ?? .spending
        isShowingCategories = true
    }
}

// MARK: - Loading
extension AssistantViewModel {
    func loadTranscript() async {
        guard let chatID else { return }
        guard store.chatExists(chatID) else { return leaveDeletedChat() }
        
        let key: [AnyHashable] = [chatID, store.revision]
        guard key != loadedKey else { return }
        
        guard let loaded = await KeyedLoad.value(key: { [chatID, store.revision] }, load: { try await store.loadMessages(of: chatID) }), self.chatID == chatID else { return }
        apply(loaded.value, key: loaded.key)
    }
    
    func loadChats() async {
        guard chatsKey != chatsLoadedKey else { return }
        guard let loaded = await KeyedLoad.value(key: { chatsKey }, load: { try await store.loadChats() }) else { return }
        
        let today = AppDependencies.now
        chats = loaded.value
        recent = loaded.value.prefix(recentLimit).map { ChatRowItem(chat: $0, isSelected: false, today: today, locale: languages.locale) }
        chatsLoadedKey = loaded.key
    }
    
    func loadStarters() async {
        guard startersKey != startersLoadedKey else { return }
        guard let loaded = await KeyedLoad.value(key: { startersKey }, load: { try await starterSpecs() }) else { return }
        
        starters = suggestions.starters(for: loaded.value)
        startersLoadedKey = loaded.key
    }
    
    private func apply(_ loaded: [AssistantMessage], key: [AnyHashable]) {
        let isOpening = loadedKey == nil
        let isGrowing = !isOpening && loaded.count > messages.count
        
        messages = loaded
        shownMessages = loaded.filter { $0.payload.isShown }
        positions = Dictionary(loaded.enumerated().map { ($0.element.id, $0.offset) }) { first, _ in first }
        loadedKey = key
        settledTurnID = manager.turn.flatMap { $0.isLive ? nil : $0.questionID }
        
        if isGrowing {
            arrivalCount += 1
            appearances = appearances.mapValues { _ in AppDependencies.now }
        }
        if awaitsQuestion, let question = loaded.last(where: { $0.payload.isQuestion }), question.id != previousQuestion {
            awaitsQuestion = false
            sentQuestionID = question.id
        } else if isOpening, isAnswering {
            sentQuestionID = manager.turn?.questionID
        } else if isOpening {
            latestRequest += 1
        }
    }
    
    private func starterSpecs() async throws -> [StarterSpec] {
        let calendar = Calendar.zazuna
        let month = calendar.monthStart(of: AppDependencies.now)
        let previous = calendar.date(byAdding: .month, value: -1, to: month) ?? month
        let snapshot = try await manager.source.make(journals: .since(calendar.dayString(from: previous)), chatDrafts: [], now: AppDependencies.now)
        let entry = self.entry
        
        return await OffMain.run { AssistantStarters.specs(snapshot: snapshot, entry: entry) }
    }
}
