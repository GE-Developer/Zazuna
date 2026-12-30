//
//  AssistantTurn.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AssistantTurn {
    var isStill: Bool {
        planRunner.isStillReading || stepRunner.isStillReading
    }
    
    var isLive: Bool {
        [.planning, .searching, .stepping].contains(phase)
    }
    
    private(set) var phase: AssistantTurnPhase
    private(set) var status = TurnStatus.reading
    
    private var state: AssistantTurnState
    private var run = UUID()
    private var work: Task<Void, Never>?
    private var isHolding = false
    
    let questionID: UUID
    let chatID: UUID
    
    private static let unsent = AssistantTurnState(planCallID: "", planBody: Data(), startedAt: .distantPast, maps: ContextMaps())
    
    private let createdAt: Date
    private let source: AssistantSnapshotSource
    private let isVisible: @MainActor () -> Bool
    private let arrived: @MainActor (UUID) -> Void
    private let planRunner = AIRunner<AssistantPlan>(task: .chat, presentsAlerts: false)
    private let stepRunner = AIRunner<AssistantWords>(task: .chatAnswer, presentsAlerts: false)
    private let store = AssistantStore.shared
    private let balanceService = BalanceService.shared
    private let balanceSettings = BalanceSettings.shared
    private let background = BackgroundTaskManager.shared
    private let haptics = HapticsManager.shared
    private let backgroundName = "Zazuna.ai"
    private let cardLimit = 8
    private let lineRoom = 3
    private let stepHistory = 4
    private let searchingDelay: Duration = .milliseconds(300)
    
    init(
        questionID: UUID,
        chatID: UUID,
        record: AssistantTurnRecord?,
        source: AssistantSnapshotSource,
        isVisible: @escaping @MainActor () -> Bool,
        arrived: @escaping @MainActor (UUID) -> Void
    ) {
        self.questionID = questionID
        self.chatID = chatID
        self.source = source
        self.isVisible = isVisible
        self.arrived = arrived
        phase = record?.phase ?? .planning
        state = record?.state ?? AssistantTurn.unsent
        createdAt = record?.createdAt ?? AppDependencies.now
        
        planRunner.onResult = { [weak self] plan in
            self?.planArrived(plan)
        }
        planRunner.onFailure = { [weak self] failure in
            self?.fail(failure, as: .planFailed)
        }
        stepRunner.onResult = { [weak self] words in
            self?.wordsArrived(words)
        }
        stepRunner.onFailure = { [weak self] failure in
            self?.stepFailed(failure)
        }
    }
    
    func start() {
        hold()
        let run = restart()
        phase = .planning
        state = Self.unsent
        guard persist() else { return }
        work = Task { await plan(run) }
    }
    
    func retry() {
        hold()
        let run = restart()
        let now = AppDependencies.now
        let failure = state.failure
        phase = AssistantFlow.next(phase, on: .retried(state))
        state.failure = nil
        
        switch phase {
        case .planning where AssistantFlow.needsNewCallID(after: failure, sentAt: state.startedAt, now: now):
            start()
        case .planning:
            guard persist() else { return }
            sendPlan()
        case .searching:
            guard let plan = state.plan else { return start() }
            work = Task { await search(plan, run: run) }
        case .stepping:
            resumeStep(after: failure, now: now)
        default:
            release()
        }
    }
    
    func stop() {
        guard isLive else { return }
        halt()
        if phase == .stepping {
            speakPlan()
        }
        phase = AssistantFlow.next(phase, on: .stopped)
        end()
    }
    
    func cancel() {
        halt()
        phase = .stopped
        release()
    }
    
    // MARK: - Plan
    
    private func plan(_ run: UUID) async {
        status = .reading
        do {
            let messages = try await store.loadMessages(of: chatID)
            guard isCurrent(run) else { return }
            guard let question = question(in: messages) else { return drop() }
            
            let now = AppDependencies.now
            let snapshot = try await source.make(journals: usualJournals(now: now), chatDrafts: drafts(in: messages), now: now)
            let earlier = earlier(in: messages)
            let (built, overview, history) = await OffMain.run {
                (AssistantContext.build(snapshot), OverviewBuilder(snapshot: snapshot).block(), AssistantHistory.items(of: earlier, snapshot: snapshot))
            }
            let callID = UUID().uuidString.lowercased()
            let request = AssistantRequests.plan(
                callID: callID,
                context: built.context,
                text: question.text,
                history: history,
                overview: overview.text
            )
            let body = try await OffMain.run { try AIClient.encode(request) }
            guard isCurrent(run) else { return }
            
            state = AssistantTurnState(planCallID: callID, planBody: body, startedAt: now, maps: built.maps, values: overview.values)
            guard persist() else { return }
            sendPlan()
        } catch {
            guard isCurrent(run) else { return }
            Log.assistant.failure("Question not prepared", error)
            fail(error as? AIFailure ?? AIFailure(.unknown), as: .planFailed)
        }
    }
    
    private func sendPlan() {
        let body = state.planBody
        status = .reading
        planRunner.start { [planRunner] run in
            await planRunner.send(body: body, run: run)
        }
    }
    
    private func planArrived(_ plan: AssistantPlan) {
        guard phase == .planning else { return }
        
        let normalized = AssistantPlanNormalizer.normalize(plan, maps: state.maps)
        guard !normalized.ops.isEmpty else { return speakAlone(normalized.text) }
        
        state.plan = normalized
        phase = AssistantFlow.next(phase, on: .planArrived)
        guard persist() else { return }
        
        let run = self.run
        work = Task { await search(normalized, run: run) }
    }
    
    private func speakAlone(_ text: String) {
        guard store.chatExists(chatID) else { return drop() }
        
        let message = text.isEmpty ? AssistantPayload.reply(AssistantReplyLine(code: .unclear)) : answer(AssistantWords(text: text, points: []), describing: [])
        let id = UUID()
        guard append(message, id: id, now: AppDependencies.now) else { return fail(AIFailure(.unknown), as: .planFailed) }
        playArrival()
        arrived(id)
        finish()
    }
    
    private func answer(_ words: AssistantWords, describing described: [DescribedCard]) -> AssistantPayload {
        let texts = [words.text] + words.points.flatMap { [$0.title, $0.text] }
        return .answer(AssistantAnswer(
            text: words.text,
            points: words.points,
            values: TokenText.cited(in: texts, of: state.values),
            describes: described.map(\.id)
        ))
    }
    
    // MARK: - Tools
    
    private func search(_ plan: AssistantPlan, run: UUID) async {
        showSearching(after: run)
        do {
            let messages = try await store.loadMessages(of: chatID)
            guard isCurrent(run) else { return }
            guard let question = question(in: messages) else { return drop() }
            
            let now = AppDependencies.now
            let maps = state.maps
            let need = AssistantJournalWindow.need(for: plan.ops, maps: maps, today: now, calendar: .zazuna)
            var made = try await source.make(journals: need, chatDrafts: drafts(in: messages), now: now)
            made.postedDrafts = postedDrafts(in: earlier(in: messages))
            let snapshot = made
            let outputs = await OffMain.run { AssistantTools.run(plan.ops, maps: maps, snapshot: snapshot) }
            let cards = await withBalance(outputs.flatMap { $0.cards }, now: now)
            let room = min(cardLimit, AssistantStore.messageLimit - store.messageCount(of: chatID) - lineRoom)
            let shown = cards.prefix(max(room, 0)).map { (id: UUID(), card: $0) }
            
            var step: AssistantTurnState?
            if AssistantFlow.needsStep(plan) {
                let earlier = earlier(in: messages)
                let (block, history) = await OffMain.run {
                    (
                        AssistantResults.block(question: question.text, sections: outputs.compactMap(\.section), locale: snapshot.locale),
                        AssistantHistory.items(of: earlier, snapshot: snapshot)
                    )
                }
                step = try await stepped(state, plan: plan, block: block, history: history, snapshot: snapshot, described: described(shown), now: now)
            }
            guard isCurrent(run) else { return }
            guard !cards.isEmpty else { return speakAlone(plan.text) }
            
            write(
                shown,
                step: step,
                leftOut: cards.count - shown.count + outputs.reduce(0) { $0 + $1.leftOut },
                replacedIDs: shown.count == cards.count ? outputs.compactMap(\.replacedID) : [],
                isNothingFound: outputs.allSatisfy(\.isEmpty),
                now: now
            )
        } catch {
            guard isCurrent(run) else { return }
            Log.assistant.failure("Cards not built", error)
            fail(error as? AIFailure ?? AIFailure(.unknown), as: .planFailed)
        }
    }
    
    private func stepped(
        _ state: AssistantTurnState,
        plan: AssistantPlan,
        block: AssistantResultsBlock,
        history: [AssistantHistoryItem],
        snapshot: AssistantSnapshot,
        described: [DescribedCard],
        now: Date
    ) async throws -> AssistantTurnState {
        let context = await OffMain.run { AssistantContext.build(snapshot).context }
        let request = AssistantRequests.step(
            callID: UUID().uuidString.lowercased(),
            parentID: state.planCallID,
            language: context.language,
            today: context.today,
            name: context.name,
            block: block.text,
            history: history.suffix(stepHistory)
        )
        var stepped = state
        stepped.stepBody = try await OffMain.run { try AIClient.encode(request) }
        stepped.stepStartedAt = now
        stepped.values = block.values
        stepped.describes = described
        stepped.isReview = AssistantFlow.isReview(plan)
        return stepped
    }
    
    private func write(
        _ cards: [(id: UUID, card: AssistantPayload)],
        step: AssistantTurnState?,
        leftOut: Int,
        replacedIDs: [UUID],
        isNothingFound: Bool,
        now: Date
    ) {
        guard store.chatExists(chatID) else { return drop() }
        
        let added = cards.filter { append($0.card, id: $0.id, now: now) }
        guard let first = added.first else { return fail(AIFailure(.unknown), as: .planFailed) }
        
        let missing = leftOut + (state.plan?.leftOut ?? 0)
        if missing > 0 {
            _ = append(.reply(AssistantReplyLine(code: .partial, leftOut: missing)), id: UUID(), now: now)
        }
        if added.count == cards.count {
            Log.assistant.attempt("Replaced card not deleted") { try store.delete(messageIDs: replacedIDs) }
        }
        if let step {
            state = step
        } else {
            speakPlan()
        }
        phase = AssistantFlow.next(phase, on: .toolsDone(needsStep: step != nil))
        
        if isVisible() {
            haptics.play(isNothingFound ? .warning : .success)
        }
        arrived(first.id)
        guard step != nil else { return end() }
        guard persist() else { return }
        sendStep()
    }
    
    private func withBalance(_ cards: [AssistantPayload], now: Date) async -> [AssistantPayload] {
        guard balanceSettings.isOn else { return cards }
        
        var shown: [AssistantPayload] = []
        for card in cards {
            guard
                case .deletion(var deletion) = card,
                deletion.rows.count == 1,
                case .balanceRecord(let id) = deletion.rows[0].ref,
                let before = try? await balanceService.load(today: now),
                let amount = before.summary?.amount
            else {
                shown.append(card)
                continue
            }
            
            let after = try? await balanceService.load(today: now, excluding: id)
            deletion.balanceBefore = MoneyValue(amount: amount, code: before.baseCode)
            deletion.balanceAfter = after?.summary?.amount.map { MoneyValue(amount: $0, code: before.baseCode) }
            shown.append(.deletion(deletion))
        }
        return shown
    }
    
    private func showSearching(after run: UUID) {
        let delay = searchingDelay
        Task {
            try? await Task.sleep(for: delay)
            guard isCurrent(run), phase == .searching else { return }
            status = .searching
        }
    }
    
    // MARK: - Step
    
    private func sendStep() {
        guard let body = state.stepBody else { return }
        status = state.isReview ? .writingReview : .writing
        stepRunner.start { [stepRunner] run in
            await stepRunner.send(body: body, run: run)
        }
    }
    
    private func resumeStep(after failure: AIFailureCode?, now: Date) {
        guard let body = state.stepBody else { return finish() }
        
        if AssistantFlow.needsNewCallID(after: failure, sentAt: state.stepStartedAt ?? state.startedAt, now: now) {
            guard let renamed = AssistantRequests.withNewCallID(body) else { return fail(AIFailure(.noParent), as: .stepFailed) }
            state.stepBody = renamed
            state.stepStartedAt = now
        }
        guard persist() else { return }
        sendStep()
    }
    
    private func wordsArrived(_ words: AssistantWords) {
        guard phase == .stepping else { return }
        
        let run = self.run
        work = Task { await write(words, describing: state.describes, run: run) }
    }
    
    private func write(_ words: AssistantWords, describing described: [DescribedCard], run: UUID) async {
        let loaded = await Log.assistant.attempt("Messages not read") { try await store.loadMessages(of: chatID) }
        guard isCurrent(run) else { return }
        guard store.chatExists(chatID) else { return drop() }
        guard let messages = loaded else { return stepFailed(AIFailure(.aiFailed)) }
        
        let current = Dictionary(uniqueKeysWithValues: messages.compactMap { message in message.payload.edition.map { (message.id, $0) } })
        guard AssistantFlow.acceptsWords(described, current: current) else { return finishQuietly() }
        guard answer(words, describing: described).isShown else { return stepFailed(AIFailure(.aiFailed)) }
        
        let id = UUID()
        var whole = words
        whole.text = [words.text, state.plan?.text ?? ""].filter { !$0.isEmpty }.joined(separator: "\n")
        guard append(answer(whole, describing: described), id: id, now: AppDependencies.now) else { return stepFailed(AIFailure(.aiFailed)) }
        playArrival()
        arrived(id)
        finish()
    }
    
    private func stepFailed(_ failure: AIFailure) {
        guard isLive else { return }
        guard let plan = state.plan, AssistantFlow.needsWords(plan) else { return finishQuietly() }
        speakPlan()
        fail(failure, as: .stepFailed)
    }
    
    private func finishQuietly() {
        guard store.chatExists(chatID) else { return drop() }
        speakPlan()
        finish()
    }
    
    private func speakPlan() {
        guard let text = state.plan?.text, !text.isEmpty else { return }
        _ = append(answer(AssistantWords(text: text, points: []), describing: []), id: UUID(), now: AppDependencies.now)
        state.plan?.text = ""
    }
    
    private func playArrival() {
        guard isVisible() else { return }
        haptics.play(.light)
    }
    
    // MARK: - Ending
    
    private func fail(_ failure: AIFailure, as next: AssistantTurnPhase) {
        guard isLive else { return }
        phase = next
        state.failure = failure.code
        end()
    }
    
    private func finish() {
        phase = .done
        end()
    }
    
    private func end() {
        release()
        guard store.chatExists(chatID) else {
            deleteTurn()
            return
        }
        
        let isSeen = isVisible()
        guard phase != .done || !isSeen else {
            deleteTurn()
            return
        }
        save(isUnseen: !isSeen)
    }
    
    private func drop() {
        halt()
        phase = .done
        release()
        deleteTurn()
    }
    
    private func halt() {
        work?.cancel()
        run = UUID()
        if planRunner.isReading {
            planRunner.cancel()
        }
        if stepRunner.isReading {
            stepRunner.cancel()
        }
    }
    
    // MARK: - Storage
    
    private func persist() -> Bool {
        guard store.chatExists(chatID) else {
            drop()
            return false
        }
        save(isUnseen: false)
        return true
    }
    
    private func save(isUnseen: Bool) {
        let record = AssistantTurnRecord(id: questionID, chatID: chatID, phase: phase, state: state, isUnseen: isUnseen, createdAt: createdAt)
        Log.assistant.attempt("Turn not saved") { try store.saveTurn(record) }
    }
    
    private func deleteTurn() {
        Log.assistant.attempt("Turn not deleted") { try store.deleteTurn(id: questionID) }
    }
    
    private func append(_ payload: AssistantPayload, id: UUID, now: Date) -> Bool {
        Log.assistant.attempt("Message not saved") { try store.append(payload, id: id, to: chatID, now: now) } != nil
    }
    
    private func restart() -> UUID {
        work?.cancel()
        run = UUID()
        return run
    }
    
    private func isCurrent(_ run: UUID) -> Bool {
        self.run == run && !Task.isCancelled
    }
    
    private func hold() {
        guard !isHolding else { return }
        isHolding = true
        background.hold(backgroundName)
    }
    
    private func release() {
        guard isHolding else { return }
        isHolding = false
        background.release(backgroundName)
    }
    
    // MARK: - Messages
    
    private func question(in messages: [AssistantMessage]) -> AssistantQuestion? {
        guard case .question(let question)? = messages.first(where: { $0.id == questionID })?.payload else { return nil }
        return question
    }
    
    private func drafts(in messages: [AssistantMessage]) -> [DraftPayload] {
        postedDrafts(in: messages).flatMap(\.drafts)
    }
    
    private func postedDrafts(in messages: [AssistantMessage]) -> [PostedDrafts] {
        messages.reversed().compactMap { message in
            guard case .drafts(let card) = message.payload else { return nil }
            return PostedDrafts(messageID: message.id, drafts: card.drafts)
        }
    }
    
    private func earlier(in messages: [AssistantMessage]) -> [AssistantMessage] {
        Array(messages.prefix { $0.id != questionID })
    }
    
    private func usualJournals(now: Date) -> JournalNeed {
        let calendar = Calendar.zazuna
        let month = calendar.monthStart(of: now)
        return .since(calendar.dayString(from: calendar.date(byAdding: .month, value: -UsualSpending.monthCount, to: month) ?? month))
    }
    
    private func described(_ cards: [(id: UUID, card: AssistantPayload)]) -> [DescribedCard] {
        cards.compactMap { id, card in
            card.edition.map { DescribedCard(id: id, edition: $0) }
        }
    }
}
