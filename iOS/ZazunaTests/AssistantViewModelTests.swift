//
//  AssistantViewModelTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct AssistantViewModelTests {
    @Test func theTextComesBackWhenTheQuestionWasNotSent() async throws {
        let server = AIServer([.greeting])
        let (usage, viewModel) = try made(server)
        viewModel.text = "How much on food?"
        
        usage.run { viewModel.send() }
        
        #expect(viewModel.text.isEmpty)
        
        usage.network.update(false)
        await until { !viewModel.text.isEmpty }
        
        #expect(viewModel.text == "How much on food?")
        #expect(viewModel.chatID == nil)
        #expect(!usage.chats.hasChats())
        #expect(server.calls.isEmpty)
    }
    
    @Test func aNewerTextIsNotReplacedByTheReturnedOne() async throws {
        let (usage, viewModel) = try made(AIServer([.greeting]))
        viewModel.text = "How much on food?"
        
        usage.run { viewModel.send() }
        viewModel.text = "And on taxi?"
        usage.network.update(false)
        await Task {}.value
        
        #expect(viewModel.text == "And on taxi?")
        #expect(!usage.chats.hasChats())
    }
    
    @Test func aSentQuestionOpensItsChatWithAnEmptyField() async throws {
        let server = AIServer([.greeting])
        let (usage, viewModel) = try made(server)
        viewModel.text = "  Hello  "
        
        usage.run { viewModel.send() }
        await until { viewModel.chatID != nil }
        await until { !viewModel.isAnswering }
        
        #expect(viewModel.text.isEmpty)
        #expect(server.calls.map { $0.text } == ["Hello"])
    }
    
    @Test func theFirstQuestionWaitsForThePermission() async throws {
        let server = AIServer([.greeting], quota: quota(hasConsent: false))
        let allowed = quota(hasConsent: true)
        let usage = try Usage.withAI(server, saveConsent: { _ in server.answerQuota(with: allowed) })
        let viewModel = usage.run { model(route: nil) }
        usage.run { usage.ai.refreshQuota() }
        await until { usage.ai.quota != nil }
        viewModel.text = "Hello"
        
        usage.run { viewModel.send() }
        
        #expect(viewModel.consent.isPresented)
        #expect(viewModel.text == "Hello")
        
        viewModel.consent.isPresented = false
        usage.run { viewModel.consent.closed() }
        
        #expect(viewModel.text == "Hello")
        #expect(!usage.chats.hasChats())
        
        usage.run { viewModel.send() }
        await usage.run { await viewModel.consent.allow() }
        usage.run { viewModel.consent.closed() }
        await until { viewModel.chatID != nil }
        await until { !viewModel.isAnswering }
        
        #expect(viewModel.text.isEmpty)
        #expect(server.calls.map { $0.text } == ["Hello"])
    }
    
    @Test func anExampleGoesIntoTheFieldAndAsksForTheKeyboard() throws {
        let (usage, viewModel) = try made(AIServer())
        
        usage.run { viewModel.start(StarterItem(id: 0, spec: .example(.lunch), title: "Coffee 5")) }
        
        #expect(viewModel.text == "Coffee 5")
        #expect(viewModel.composer.insertCount == 1)
        #expect(viewModel.questionCount == 0)
    }
    
    @Test func onlyReturnEndsAQuestion() async throws {
        let server = AIServer([.greeting])
        let (usage, viewModel) = try made(server)
        
        viewModel.text = "Hello\n"
        usage.run { viewModel.textChanged(from: "Hello", to: "Hello\n") }
        
        #expect(viewModel.text == "Hello\n")
        #expect(viewModel.questionCount == 0)
        
        viewModel.composer.returnPressed(withShift: true)
        usage.run { viewModel.textChanged(from: "Hello", to: "Hello\n") }
        
        #expect(viewModel.questionCount == 0)
        
        viewModel.composer.returnPressed(withShift: false)
        usage.run { viewModel.textChanged(from: "Hello", to: "Hello\n") }
        await until { viewModel.chatID != nil }
        await until { !viewModel.isAnswering }
        
        #expect(viewModel.text.isEmpty)
        #expect(server.calls.map { $0.text } == ["Hello"])
    }
    
    @Test func everySentQuestionIsCounted() async throws {
        let (usage, viewModel) = try made(AIServer([.greeting]))
        
        usage.run { viewModel.send() }
        
        #expect(viewModel.questionCount == 0)
        
        viewModel.text = "Hello"
        usage.run { viewModel.send() }
        
        #expect(viewModel.questionCount == 1)
        
        await until { viewModel.chatID != nil }
        await until { !viewModel.isAnswering }
        usage.run { viewModel.start(StarterItem(id: 0, spec: .due, title: "Due This Week")) }
        
        #expect(viewModel.questionCount == 2)
    }
    
    @Test func anotherChatIsPushedAndTheOpenOneStays() async throws {
        let (usage, viewModel) = try made(AIServer([.greeting]))
        viewModel.text = "Hello"
        
        usage.run { viewModel.send() }
        await until { viewModel.chatID != nil }
        await until { !viewModel.isAnswering }
        let open = try #require(viewModel.chatID)
        
        #expect(viewModel.showsChats)
        
        viewModel.newChat()
        let route = try #require(viewModel.openedChat)
        let pushed = usage.run { model(route: route) }
        
        #expect(route.chatID == nil)
        #expect(viewModel.chatID == open)
        #expect(pushed.isEmptyChat)
        #expect(!pushed.showsChats)
        
        viewModel.openChat(open)
        
        #expect(viewModel.openedChat?.chatID == open)
    }
    
    @Test func aDeletedChatBecomesANewOneAndAPushedOneCloses() async throws {
        let (usage, _) = try made(AIServer())
        let manager = usage.run { AssistantManager(source: AssistantSnapshotSource { .light }) }
        let chat = try seededChat(in: usage.chats, messages: 2)
        let root = usage.run { model(route: nil, manager: manager) }
        let pushed = usage.run { model(route: ChatRoute(chatID: chat.id), manager: manager) }
        root.composer.chatID = chat.id
        await usage.run {
            await root.loadTranscript()
            await root.loadChats()
            await pushed.loadTranscript()
        }
        
        #expect(root.title == "Кафе в ноябре")
        #expect(!root.isEmptyChat && !pushed.isEmptyChat)
        
        usage.run { root.requestChatDeletion() }
        
        #expect(root.isShowingChatDeletion)
        #expect(usage.chats.chatExists(chat.id))
        
        usage.run { root.deleteChat() }
        await until { !usage.chats.chatExists(chat.id) }
        await usage.run {
            await root.loadTranscript()
            await pushed.loadTranscript()
        }
        
        #expect(root.isEmptyChat && root.shownMessages.isEmpty)
        #expect(!root.isDeleted)
        #expect(pushed.isDeleted)
        #expect(pushed.shownMessages.count == 2)
    }
    
    @Test func startersAreReadAgainAfterANewRegularIncome() throws {
        let (usage, viewModel) = try made(AIServer())
        let before = viewModel.startersKey
        
        #expect(viewModel.startersKey == before)
        
        try usage.plans.save(Fixture.plan())
        
        #expect(viewModel.startersKey != before)
    }
    
    @Test func theChatListIsReadAgainOnANewDay() throws {
        let (usage, viewModel) = try made(AIServer())
        let before = viewModel.chatsKey
        
        usage.run(at: Usage.now.addingTimeInterval(3_600)) { viewModel.refreshToday() }
        
        #expect(viewModel.chatsKey == before)
        
        usage.run(at: Usage.now.addingTimeInterval(86_400)) { viewModel.refreshToday() }
        
        #expect(viewModel.chatsKey != before)
    }
    
    // MARK: - Starters
    
    @Test func theAssetsStarterIsAQuestionAndTheDebtsStarterOpensTheListForFree() async throws {
        let question = "How are my assets doing?"
        let server = AIServer([.greeting])
        let (usage, asking) = try made(server)
        let opening = usage.run { model(route: nil) }
        _ = try usage.debt("Кредит", 10_000)
        
        usage.run { opening.start(StarterItem(id: 0, spec: .debts, title: "My Debts")) }
        await until { opening.chatID != nil }
        
        let chat = try #require(opening.chatID)
        guard case .show(let card)? = try await usage.chats.loadMessages(of: chat).last?.payload else {
            Issue.record("The list is a show card")
            return
        }
        #expect(card.type == .debts)
        #expect(server.calls.isEmpty)
        
        usage.run { asking.start(StarterItem(id: 0, spec: .assets, title: question)) }
        await until { asking.chatID != nil }
        await until { !asking.isAnswering }
        
        #expect(server.calls.map { $0.text } == [question])
    }
    
    @Test func whatNeedsAnAnswerRestsWhileNothingCanBeSent() throws {
        let (usage, viewModel) = try made(AIServer())
        let item = { (spec: StarterSpec) in StarterItem(id: 0, spec: spec, title: "Starter") }
        let question = FollowUpItem(id: 0, title: "And in October?", op: nil)
        let list = FollowUpItem(id: 1, title: "My Debts", op: AssistantOp(kind: .show, type: "debts"))
        
        usage.run {
            #expect(viewModel.canPost)
            #expect([.assets, .review(month: "2026-10"), .due, .example(.lunch)].allSatisfy { viewModel.isEnabled(item($0)) })
            #expect([question, list].allSatisfy { viewModel.isEnabled($0) })
            
            usage.network.update(false)
            
            #expect(!viewModel.canPost)
            #expect(![.assets, .review(month: "2026-10")].contains { viewModel.isEnabled(item($0)) })
            #expect([.due, .debts, .goals, .example(.lunch)].allSatisfy { viewModel.isEnabled(item($0)) })
            #expect([question, list].map { viewModel.isEnabled($0) } == [false, true])
        }
    }
    
    @Test func localStartersWaitForTheAnswer() async throws {
        let gate = Gate()
        let (usage, viewModel) = try made(AIServer([.held(gate, .greeting)]))
        let due = StarterItem(id: 0, spec: .due, title: "Due This Week")
        viewModel.text = "Hello"
        
        usage.run { viewModel.send() }
        await gate.waitUntilReached()
        await until { viewModel.chatID != nil }
        
        #expect(!viewModel.isEnabled(due))
        #expect(!viewModel.canRun)
        
        gate.open()
        await until { !viewModel.isAnswering }
        
        #expect(viewModel.isEnabled(due))
        #expect(viewModel.canRun)
    }
    
    @Test func aFullChatTakesNoNewCard() throws {
        let (usage, viewModel) = try made(AIServer())
        let chat = try seededChat(in: usage.chats, messages: AssistantStore.messageLimit)
        let full = usage.run { model(route: ChatRoute(chatID: chat.id)) }
        
        #expect(usage.run { viewModel.canRun })
        #expect(!usage.run { full.canRun })
    }
    
    @Test func tryAgainComesBackWithTheComposer() async throws {
        let (usage, _) = try made(AIServer())
        let chat = try seededChat(in: usage.chats, messages: 1)
        var state = AssistantTurnState(planCallID: "plan", planBody: Data(), startedAt: Usage.now, maps: ContextMaps())
        state.failure = .limit
        try usage.chats.saveTurn(AssistantTurnRecord(id: chat.messages[0].id, chatID: chat.id, phase: .planFailed, state: state, isUnseen: false, createdAt: Usage.now))
        let viewModel = usage.run { model(route: ChatRoute(chatID: chat.id)) }
        await usage.run { await viewModel.loadTranscript() }
        let action = { usage.run { viewModel.failure(after: chat.messages[0])?.actionTitle } }
        
        #expect(action() == CommonTitles().retry)
        
        usage.network.update(false)
        
        #expect(action() == nil)
        
        usage.network.update(true)
        
        #expect(action() == CommonTitles().retry)
    }
    
    @Test func tryAgainWaitsForTheAnswerInAnotherChat() async throws {
        let gate = Gate()
        let (usage, _) = try made(AIServer([.held(gate, .greeting)]))
        let manager = usage.run { AssistantManager(source: AssistantSnapshotSource { .light }) }
        let chat = try seededChat(in: usage.chats, messages: 1)
        let other = try seededChat(in: usage.chats).id
        var state = AssistantTurnState(planCallID: "plan", planBody: Data(), startedAt: Usage.now, maps: ContextMaps())
        state.failure = .offline
        try usage.chats.saveTurn(AssistantTurnRecord(id: chat.messages[0].id, chatID: chat.id, phase: .planFailed, state: state, isUnseen: false, createdAt: Usage.now))
        let viewModel = usage.run { model(route: ChatRoute(chatID: chat.id), manager: manager) }
        await usage.run { await viewModel.loadTranscript() }
        let action = { usage.run { viewModel.failure(after: chat.messages[0])?.actionTitle } }
        
        #expect(action() == CommonTitles().retry)
        
        _ = await usage.run { await manager.send("Hello", to: other) }
        await gate.waitUntilReached()
        
        #expect(action() == nil)
        
        gate.open()
        await until { manager.turn?.isLive == false }
        
        #expect(action() == CommonTitles().retry)
    }
    
    // MARK: - Records
    
    @Test func aLockedRecordOpensThePaywall() throws {
        let (usage, viewModel) = try made(AIServer())
        _ = try usage.asset("Квартира", 100_000, minutesAgo: 1)
        let car = try usage.asset("Машина", 20_000)
        let actions: [(TargetRef) -> Void] = [{ viewModel.show($0) }, { viewModel.edit($0) }, { viewModel.link(LinkCard(target: $0)) }]
        
        usage.run { viewModel.show(.asset(car.id)) }
        
        #expect(usage.router.paywall == nil)
        #expect(viewModel.writer.assets.assetToShow?.id == car.id)
        
        viewModel.writer.assets.assetToShow = nil
        usage.purchases.testTier = .free
        for action in actions {
            usage.router.paywall = nil
            usage.run { action(.asset(car.id)) }
            
            #expect(usage.router.paywall == .locked)
            #expect(viewModel.writer.assets.assetToShow == nil)
        }
    }
    
    // MARK: - Transcript
    
    @Test func theCardsAreMadeAgainOnlyAfterAChange() throws {
        let (usage, viewModel) = try made(AIServer())
        let revision = { usage.run { viewModel.itemRevision } }
        var revisions = [revision()]
        
        #expect(revision() == revisions[0])
        
        _ = try usage.spend(350, on: "2026-11-27")
        revisions.append(revision())
        usage.currency.choose(entry: "EUR")
        revisions.append(revision())
        usage.run(at: Usage.now.addingTimeInterval(86_400)) { viewModel.refreshToday() }
        revisions.append(revision())
        
        #expect(Set(revisions).count == 4)
        #expect(revision() == revisions.last)
    }
    
    @Test func theStatusStaysUntilTheWordsAreLoaded() async throws {
        let gate = Gate()
        let (usage, viewModel) = try made(AIServer([.search, .held(gate, .words("Food costs the most"))]))
        _ = try usage.spend(1_000, on: "2026-11-20", note: "Nikora")
        viewModel.text = "Food?"
        
        usage.run { viewModel.send() }
        await gate.waitUntilReached()
        await until { viewModel.chatID != nil }
        await usage.run { await viewModel.loadTranscript() }
        
        #expect(viewModel.statusTitle == L10n("Assistant.writing"))
        #expect(viewModel.bottomID == viewModel.statusID)
        
        gate.open()
        await until { !viewModel.isAnswering }
        
        #expect(viewModel.statusTitle == L10n("Assistant.writing"))
        
        await usage.run { await viewModel.loadTranscript() }
        
        #expect(viewModel.statusTitle == nil)
        #expect(viewModel.shownMessages.count == 3)
    }
    
    @Test func aFinishedAnswerShowsNoStatusWhenItsChatIsOpenedAgain() async throws {
        let (usage, viewModel) = try made(AIServer([.greeting]))
        viewModel.text = "Hello"
        
        usage.run { viewModel.send() }
        await until { viewModel.chatID != nil }
        await until { !viewModel.isAnswering }
        
        #expect(viewModel.statusTitle == nil)
        
        await usage.run { await viewModel.loadTranscript() }
        
        #expect(viewModel.statusTitle == nil)
        #expect(viewModel.shownMessages.count == 2)
    }
    
    @Test(arguments: [(AIServer.Reply.greeting, "Hello!" as String?), (AIServer.Reply.plan(), nil)])
    func anAnswerWithoutACardIsReadAloud(_ reply: AIServer.Reply, _ spoken: String?) async throws {
        let (usage, viewModel) = try made(AIServer([reply]))
        viewModel.text = "Hello"
        
        usage.run { viewModel.send() }
        await until { viewModel.chatID != nil }
        await until { !viewModel.isAnswering }
        await usage.run { await viewModel.loadTranscript() }
        let arrival = try #require(viewModel.arrival)
        
        #expect(usage.run { viewModel.announcement(for: arrival) } == spoken ?? L10n("Chat.unreadable.message"))
    }
    
    @Test func aWriteCardIsArmedAgainWhenAMessageArrives() async throws {
        let (usage, _) = try made(AIServer())
        let chat = try seededChat(in: usage.chats).id
        let taxi = DraftPayload(id: UUID(), type: .spend, title: "Такси", amount: 15, currency: "RUB", day: "2026-11-27")
        let card = try usage.chats.append(.drafts(DraftsCard(drafts: [taxi])), id: UUID(), to: chat, now: Usage.now)
        let viewModel = usage.run { model(route: ChatRoute(chatID: chat)) }
        let arrival = Usage.now.addingTimeInterval(10)
        
        await usage.run { await viewModel.loadTranscript() }
        usage.run { viewModel.cardAppeared(card.id) }
        try usage.chats.append(answer(describing: card.id), id: UUID(), to: chat, now: arrival)
        await usage.run(at: arrival) { await viewModel.loadTranscript() }
        usage.run(at: arrival.addingTimeInterval(0.3)) { viewModel.tap(.row(0), in: card.id) }
        
        #expect(usage.spends.spend(id: taxi.id) == nil)
        
        usage.run(at: arrival.addingTimeInterval(1)) { viewModel.tap(.row(0), in: card.id) }
        
        #expect(usage.spends.spend(id: taxi.id) != nil)
    }
    
    @Test func onlyTheWordsOfAReviewCarryTheDisclaimer() async throws {
        let (usage, _) = try made(AIServer())
        let chat = try seededChat(in: usage.chats).id
        let review = try usage.chats.append(.review(ReviewCard(month: "2026-10", day: "2026-11-28", baseCode: Usage.baseCode)), id: UUID(), to: chat, now: Usage.now)
        let search = try usage.chats.append(.search(SearchCard(query: SearchQuery(), day: "2026-11-28", baseCode: Usage.baseCode)), id: UUID(), to: chat, now: Usage.now)
        let answers = try [review, search].map { try usage.chats.append(answer(describing: $0.id), id: UUID(), to: chat, now: Usage.now) }
        let viewModel = usage.run { model(route: ChatRoute(chatID: chat)) }
        
        await usage.run { await viewModel.loadTranscript() }
        let disclaimers = usage.run { answers.map { viewModel.item(for: $0, revision: viewModel.itemRevision) } }.map { item -> String? in
            guard case .words(let words)? = item else { return nil }
            return words.disclaimer
        }
        
        #expect(disclaimers == [L10n("Assistant.disclaimer"), nil])
    }
    
    // MARK: - Helpers
    
    private func made(_ server: AIServer) throws -> (usage: Usage, viewModel: AssistantViewModel) {
        let usage = try Usage.withAI(server)
        return (usage, usage.run { model(route: nil) })
    }
    
    private func quota(hasConsent: Bool) -> AIServer.Reply {
        .json(200, #"{"ok":true,"quota":{"plan":"premium","enabled":true,"consent":\#(hasConsent),"tasks":["chat","chat_answer"],"chat":{"used":0,"limit":10}}}"#)
    }
    
    private func answer(describing cardID: UUID) -> AssistantPayload {
        .answer(AssistantAnswer(text: "Всё хорошо", points: [], values: [:], describes: [cardID]))
    }
    
    private func model(route: ChatRoute?, manager: AssistantManager? = nil) -> AssistantViewModel {
        AssistantViewModel(entry: nil, route: route, manager: manager ?? AssistantManager(source: AssistantSnapshotSource { .light })) { _, _ in true }
    }
}
