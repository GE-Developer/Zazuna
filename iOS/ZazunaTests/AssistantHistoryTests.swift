//
//  AssistantHistoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AssistantHistoryTests {
    private let today = Fixture.moment("2026-12-15", 15)
    private let chatID = UUID()
    private let price = FactValue.money(MoneyValue(amount: 1_500, code: "RUB"))
    
    // MARK: - Turns
    
    @Test func onlyTheLastFourTurnsAreSentOldestFirst() {
        let payloads = (1...6).flatMap { [question("Question \($0)"), answer("Answer \($0)")] }
        let items = AssistantHistory.items(of: messages(payloads), snapshot: .reading(today: today))
        
        #expect(items.map(\.role) == [.user, .app, .user, .app, .user, .app, .user, .app])
        #expect(items.map(\.text) == (3...6).flatMap { ["Question \($0)", "said: Answer \($0)"] })
    }
    
    @Test func aQuestionWithoutAnAnswerStandsAlone() {
        let items = AssistantHistory.items(of: messages([question("Hi"), .notice, question("And?"), answer("")]), snapshot: .reading(today: today))
        
        #expect(items == [AssistantHistoryItem(role: .user, text: "Hi"), AssistantHistoryItem(role: .user, text: "And?")])
    }
    
    @Test func theAnswerComesFirstWithItsValuesAndWithoutMarks() {
        let points = [AssistantPoint(kind: .tip, title: "Кафе", text: "Чаще по выходным.")]
        let said = AssistantPayload.answer(AssistantAnswer(text: "Ушло {f1}.\nЭто {f9}много.", points: points, values: ["f1": price], describes: []))
        let amount = AIText.clean(FactFormatter(locale: Locale(identifier: "en_US"), calendar: Fixture.calendar).string(price), limit: .max)
        let text = text(of: [.review(ReviewCard(month: "2026-11", day: "2026-12-15", baseCode: "RUB")), said])
        
        #expect(text == "said: Ушло \(amount). Это много. Кафе Чаще по выходным. | review 2026-11")
    }
    
    @Test func aLongAnswerKeepsItsEndAndALongQuestionItsStart() throws {
        let long = (1...400).map { "слово\($0)" }.joined(separator: " ")
        let items = AssistantHistory.items(of: messages([question(long), answer(long)]), snapshot: .reading(today: today))
        let app = try #require(items.last)
        
        #expect(items.allSatisfy { $0.text.utf16.count <= ($0.role == .user ? 500 : 1_000) })
        #expect(items.first?.text.hasPrefix("слово1 слово2 ") == true)
        #expect(long.contains((items.first?.text ?? "") + " "))
        #expect(app.text.hasPrefix("said: слово"))
        #expect(app.text.hasSuffix(" слово400"))
        #expect(long.contains(" " + app.text.dropFirst("said: ".count)))
    }
    
    @Test func longListsKeepFiveNamesAndNeverBreakAName() throws {
        let payments = (1...10).map { index in
            Fixture.payment(name: String(repeating: "Подписка", count: 6) + "🎬\(index)" + String(repeating: "😀", count: 4))
        }
        let card = AssistantPayload.action(ActionCard(action: .pause, rows: payments.map { WriteTarget(ref: .payment($0.id)) }))
        let summary = text(of: [card, card, card, card], in: .reading(today: today, payments: payments))
        let text = try #require(summary)
        
        #expect(text.utf16.count <= 1_000)
        #expect(text.hasPrefix("act pause Подписка"))
        #expect(text.contains(" +5"))
        #expect(!text.contains("\u{FFFD}"))
        #expect(payments.prefix(5).allSatisfy { text.contains(AIText.clean($0.name, limit: 60)) })
        #expect(!text.contains(payments[5].name))
    }
    
    // MARK: - Written records
    
    @Test func addedRecordsCarryTheirWords() {
        let draft = DraftPayload(id: UUID(), type: .spend, title: "コーヒー", amount: 5, currency: "GEL", day: "2026-12-15")
        let other = DraftPayload(id: UUID(), type: .spend, title: "タクシー", amount: 15, currency: "GEL", day: "2026-12-15")
        let saved = Spend(amount: 15, currencyCode: "GEL", day: Fixture.day("2026-12-14"), note: "Taxi", createdAt: today)
        let debt = Debt(name: "Mike", kind: .borrowed, amount: 300, currencyCode: "GEL")
        let snapshot = AssistantSnapshot.reading(today: today, debts: [debt], spends: [saved])
        let added = DraftPayload(id: saved.id, type: .spend).markedDone
        
        #expect(text(of: [drafts([draft, other])], in: snapshot) == "add spend コーヒー 5 GEL 2026-12-15, spend タクシー 15 GEL 2026-12-15 (not saved)")
        #expect(text(of: [drafts([added])], in: snapshot) == "add spend Taxi 15 GEL 2026-12-14 (added)")
        #expect(text(of: [drafts([DraftPayload(id: debt.id, type: .debt)])], in: snapshot) == "add debt Mike 300 GEL borrowed (added)")
        #expect(text(of: [drafts([added, draft])], in: snapshot) == "add spend Taxi 15 GEL 2026-12-14 (added), spend コーヒー 5 GEL 2026-12-15 (not saved)")
    }
    
    @Test func deletedRecordsKeepTheirWords() {
        let taxi = Spend(amount: 15, currencyCode: "GEL", day: Fixture.day("2026-12-14"), note: "Taxi", createdAt: today)
        let snapshot = AssistantSnapshot.reading(today: today, spends: [taxi])
        let query = SearchQuery(intent: .find, kinds: [.spending], words: ["taksi"], from: "2026-12-14", to: "2026-12-14")
        let deletion: ([WriteTarget]) -> AssistantPayload = { .deletion(DeletionCard(type: .spend, rows: $0, query: query)) }
        let gone = WriteTarget(ref: .spend(UUID()), words: "Bolt 8 GEL 2026-12-14").markedDone
        
        #expect(text(of: [deletion([WriteTarget(ref: .spend(taxi.id))])], in: snapshot) == "delete spend Taxi 15 GEL 2026-12-14 (not done)")
        #expect(text(of: [deletion([gone])], in: snapshot) == "delete spend Bolt 8 GEL 2026-12-14 (deleted)")
        #expect(text(of: [deletion([WriteTarget(ref: .spend(UUID()))])], in: snapshot) == "delete spend; words taksi; 2026-12-14 (not done)")
    }
    
    @Test func aWriteThatMatchedNothingSaysSo() {
        let query = SearchQuery(intent: .find, kinds: [.spending], words: ["taxi"], preset: .allTime)
        let earned = SearchQuery(intent: .find, kinds: [.income], words: ["bonus"], from: "2026-12-14", to: "2026-12-14")
        
        #expect(text(of: [.action(ActionCard(action: .change, query: query))]) == "edit; spend; words taxi; all time (nothing found)")
        #expect(text(of: [.action(ActionCard(action: .change, query: earned))]) == "edit; income; words bonus; 2026-12-14 (nothing found)")
        #expect(text(of: [.deletion(DeletionCard(type: .spend, rows: [], query: query))]) == "delete spend; words taxi; all time (nothing found)")
    }
    
    @Test func editsNameTheRecordAndItsNewValues() {
        let taxi = Spend(amount: 15, currencyCode: "GEL", day: Fixture.day("2026-12-14"), note: "Taxi", createdAt: today)
        let snapshot = AssistantSnapshot.reading(today: today, name: "Анна", spends: [taxi])
        let lines = [ChangeLine(field: .record(.amount), after: .money(MoneyValue(amount: 20, code: "GEL"))), ChangeLine(field: .record(.date), after: .day("2026-12-15"))]
        let proposal = DraftPayload(id: taxi.id, type: .spend, title: "Taxi", amount: 20)
        let edit = AssistantPayload.change(ChangeCard(target: .spend(taxi.id), proposal: proposal, lines: lines))
        let theme = AssistantPayload.change(ChangeCard(setting: .theme, value: "light"))
        let same = AssistantPayload.change(ChangeCard(setting: .theme, value: "dark"))
        
        #expect(text(of: [edit], in: snapshot) == "edit spend Taxi 15 GEL 2026-12-14; amount 20 GEL, date 2026-12-15 (not saved)")
        #expect(text(of: [theme], in: snapshot) == "edit settings; theme light (not saved)")
        #expect(text(of: [same], in: snapshot) == "edit settings; theme dark (already applied)")
    }
    
    @Test func aBulkEditSaysWhatItChanges() {
        let food = PaymentCategory(kind: .spending, sortOrder: 0)
        let taxi = Spend(amount: 15, currencyCode: "GEL", day: Fixture.day("2026-12-14"), note: "Taxi", createdAt: today)
        let snapshot = AssistantSnapshot.reading(today: today, categories: [food], categoryNames: [food.id: "Food"], spends: [taxi])
        let bulk: (DraftPayload) -> AssistantPayload = { .action(ActionCard(action: .change, rows: [WriteTarget(ref: .spend(taxi.id), done: true)], proposal: $0)) }
        let line = ChangeLine(field: .record(.category), before: .text(food.id.uuidString))
        let moved = ChangeLine(field: .record(.category), after: .text(food.id.uuidString))
        let single: (ChangeLine) -> AssistantPayload = { .change(ChangeCard(target: .spend(taxi.id), lines: [$0])) }
        
        #expect(text(of: [bulk(DraftPayload(id: UUID(), type: .spend, categoryID: food.id))], in: snapshot) == "edit category Food: Taxi 15 GEL 2026-12-14 (changed)")
        #expect(text(of: [bulk(DraftPayload(id: UUID(), type: .spend, clears: [.category]))], in: snapshot) == "edit category none: Taxi 15 GEL 2026-12-14 (changed)")
        for (isAlready, outcome) in [(true, "already changed"), (false, "not saved")] {
            let row = WriteTarget(ref: .spend(taxi.id), isAlready: isAlready)
            let card = ActionCard(action: .change, rows: [row], proposal: DraftPayload(id: UUID(), type: .spend, categoryID: food.id))
            #expect(text(of: [.action(card)], in: snapshot) == "edit category Food: Taxi 15 GEL 2026-12-14 (\(outcome))")
        }
        #expect(text(of: [single(line)], in: snapshot) == "edit spend Taxi 15 GEL 2026-12-14; category none (not saved)")
        #expect(text(of: [single(moved)], in: snapshot) == "edit spend Taxi 15 GEL 2026-12-14; category Food (not saved)")
    }
    
    @Test func outcomesComeFromTheMarksAndTheStore() {
        var paused = Fixture.payment(name: "Disney+")
        paused.isArchived = true
        var netflix = Fixture.payment(name: "Netflix")
        netflix.setPaidAmount(100, on: Fixture.day("2026-12-15"))
        let spotify = Fixture.payment(name: "Spotify")
        let snapshot = AssistantSnapshot.reading(today: today, payments: [paused, netflix, spotify])
        let charge = TargetRef.charge(payment: netflix.id, day: "2026-12-15")
        let action: (ActKind, WriteTarget) -> String? = { kind, row in
            text(of: [.action(ActionCard(action: kind, rows: [row]))], in: snapshot)
        }
        
        #expect(action(.pause, WriteTarget(ref: .payment(netflix.id), done: true)) == "act pause Netflix (paused)")
        #expect(action(.pause, WriteTarget(ref: .payment(paused.id))) == "act pause Disney+ (already paused)")
        #expect(action(.pause, WriteTarget(ref: .payment(spotify.id))) == "act pause Spotify (not done)")
        #expect(action(.resume, WriteTarget(ref: .payment(spotify.id))) == "act resume Spotify (already active)")
        #expect(action(.markPaid, WriteTarget(ref: charge))?.hasSuffix("(already paid)") == true)
        #expect(action(.markPaid, WriteTarget(ref: charge, effect: price))?.hasSuffix("(not done)") == true)
        #expect(text(of: [.reply(AssistantReplyLine(code: .unclear))]) == "could not answer")
        #expect(text(of: [.reply(AssistantReplyLine(code: .partial))]) == "not everything fit")
    }
    
    @Test func recordsFoundInTheStoreNeedNoMarks() {
        let goal = Goal(name: "Отпуск", currencyCode: "RUB")
        let move = GoalMove(goalID: goal.id, currencyCode: "RUB")
        let entry = Fixture.entry(.income, 40_000)
        let snapshot = AssistantSnapshot.reading(today: today, goals: [goal], moves: [move], entries: [entry.assetID: [entry]])
        let deletion: (TargetRef) -> String? = { ref in
            text(of: [.deletion(DeletionCard(type: .goal, rows: [WriteTarget(ref: ref)]))], in: snapshot)
        }
        let copy: (UUID) -> String? = { id in
            text(of: [.action(ActionCard(action: .repeatToday, rows: [WriteTarget(ref: .ledgerEntry(UUID()), createID: id)]))], in: snapshot)
        }
        
        #expect(deletion(.goal(UUID()))?.hasSuffix("(already deleted)") == true)
        #expect(deletion(.goal(goal.id))?.hasSuffix("(not done)") == true)
        #expect(deletion(.spend(UUID()))?.hasSuffix("(not done)") == true)
        #expect(copy(entry.id)?.hasSuffix("(repeated)") == true)
        #expect(copy(UUID())?.hasSuffix("(not done)") == true)
    }
    
    // MARK: - Reads
    
    @Test func aListOfDebtsKeepsItsSide() {
        let texts = [nil, DebtKind.borrowed, .lent].map { kind in
            text(of: [.show(ShowCard(type: .debts, query: ShowQuery(debtKind: kind), day: "2026-12-15"))])
        }
        
        #expect(texts == ["show debts", "show debts borrowed", "show debts lent"])
        #expect(text(of: [.show(ShowCard(type: .payments, query: ShowQuery(kinds: [.subscription, .expense]), day: "2026-12-15"))]) == "show payments; kinds subscription, bill")
    }
    
    @Test(arguments: [
        (CostMode.timeAdjusted, CostPeriod.month, "mode average; period month"),
        (.stillToPay, .year, "mode left; period year"),
        (.billedSoFar, .month, "mode paid; period month")
    ])
    func aSumOfPaymentsKeepsItsModeAndPeriod(mode: CostMode, period: CostPeriod, words: String) {
        let query = ShowQuery(kinds: [.expense], limit: 3, mode: mode, period: period)
        let plans = ShowQuery(period: period)
        
        #expect(text(of: [.show(ShowCard(type: .payments, query: query, day: "2026-12-15"))]) == "show payments; kinds bill; \(words); limit 3")
        #expect(text(of: [.show(ShowCard(type: .plans, query: plans, day: "2026-12-15"))]) == "show plans; period \(period.rawValue)")
    }
    
    @Test func whatWasAskedAboutTheFutureStaysInTheLine() {
        let outlook = ShowQuery(date: "2027-01-31", amount: MoneyValue(amount: 200, code: "EUR"))
        let rate = ShowQuery(amount: MoneyValue(amount: 50, code: "EUR"), toCurrency: "USD")
        
        #expect(text(of: [.show(ShowCard(type: .outlook, query: outlook, day: "2026-12-15"))]) == "show outlook; date 2027-01-31; amount 200 EUR")
        #expect(text(of: [.show(ShowCard(type: .rate, query: rate, day: "2026-12-15"))]) == "show rate; amount 50 EUR; in USD")
    }
    
    @Test func aListOfPaymentsKeepsItsOrderAndLimits() {
        let query = ShowQuery(kinds: [.subscription], sort: .largest, limit: 3, minAmount: MoneyValue(amount: 5, code: "USD"), maxAmount: MoneyValue(amount: 20, code: "USD"))
        
        #expect(text(of: [.show(ShowCard(type: .payments, query: query, day: "2026-12-15"))]) == "show payments; kinds subscription; largest; limit 3; min 5 USD; max 20 USD")
    }
    
    @Test func aSearchKeepsEveryFilterAndItsRows() {
        let cafe = PaymentCategory(kind: .spending, sortOrder: 0)
        let snapshot = AssistantSnapshot.reading(today: today, categories: [cafe], categoryNames: [cafe.id: "Кафе"])
        let query = SearchQuery(
            intent: .find, kinds: [.spending], categoryIDs: [cafe.id], words: ["Bolt"], from: "2026-11-01", to: "2026-11-30",
            minAmount: 10, maxAmount: 50, currency: "GEL", toCurrency: "USD", sort: .largest, limit: 3, skip: 3
        )
        let top = [SearchTopRow(name: "Bolt", amount: MoneyValue(amount: 40, code: "RUB"), day: "2026-11-08")]
        let amount = FactFormatter(locale: Locale(identifier: "en_US"), calendar: Fixture.calendar).string(.money(top[0].amount))
        
        #expect(text(of: [search(query, top: top)], in: snapshot) == """
        search find; kinds one_time; categories Кафе; words Bolt; min 10 GEL; max 50 GEL; largest; limit 3; skip 3; 2026-11-01..2026-11-30; in USD; \
        rows: Bolt \(amount) 2026-11-08
        """)
    }
    
    @Test func aSearchSaysExceptAndTurnsItsPresetIntoDates() {
        let compared = SearchQuery(intent: .compare, kinds: [.expense], from: "2026-11-01", to: "2026-11-30")
        var card = SearchCard(query: compared, day: "2026-12-15", baseCode: "RUB")
        card.comparison = SearchComparison(from: "2026-10-01", to: "2026-10-31", total: 0)
        
        #expect(text(of: [search(SearchQuery(words: ["такси"], except: true, preset: .thisMonth))]) == "search total; except words такси; 2026-12-01..2026-12-15")
        #expect(text(of: [search(SearchQuery(group: .weekday, preset: .allTime))]) == "search total; by weekday; all time")
        #expect(text(of: [.search(card)]) == "search compare; kinds bill; 2026-11-01..2026-11-30 vs 2026-10-01..2026-10-31")
    }
    
    // MARK: - Helpers
    
    private func text(of payloads: [AssistantPayload], in snapshot: AssistantSnapshot? = nil) -> String? {
        AssistantHistory.items(of: messages([question("q")] + payloads), snapshot: snapshot ?? .reading(today: today)).last { $0.role == .app }?.text
    }
    
    private func question(_ text: String) -> AssistantPayload {
        .question(AssistantQuestion(text: text))
    }
    
    private func answer(_ text: String) -> AssistantPayload {
        .answer(AssistantAnswer(text: text, points: [], values: [:], describes: []))
    }
    
    private func drafts(_ drafts: [DraftPayload]) -> AssistantPayload {
        .drafts(DraftsCard(drafts: drafts))
    }
    
    private func search(_ query: SearchQuery, top: [SearchTopRow] = []) -> AssistantPayload {
        .search(SearchCard(query: query, day: "2026-12-15", baseCode: "RUB", top: top))
    }
    
    private func messages(_ payloads: [AssistantPayload]) -> [AssistantMessage] {
        payloads.enumerated().map { index, payload in
            AssistantMessage(id: UUID(), chatID: chatID, order: index, createdAt: today, payload: payload)
        }
    }
}
