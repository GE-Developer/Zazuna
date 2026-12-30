//
//  AssistantPayloadTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AssistantPayloadTests {
    private let cafe = UUID()
    private let rent = UUID()
    private let netflix = UUID()
    private let taxi = UUID()
    private let card = UUID()
    private let record = UUID()
    
    private var draft: DraftPayload {
        DraftPayload(
            id: UUID(),
            type: .subscription,
            title: "Netflix",
            note: "Семейный",
            amount: Decimal(string: "12.99"),
            currency: "USD",
            day: "2026-12-15",
            endDay: "2027-12-15",
            cycle: .monthly,
            categoryID: cafe,
            reminder: .oneDay,
            marks: [.amount, .cycle],
            duplicate: "Netflix"
        )
    }
    
    private var samples: [AssistantPayload] {
        [
            .question(AssistantQuestion(text: "Сколько на кафе?\nЗа ноябрь")),
            .question(AssistantQuestion(text: "By Place")),
            .reply(AssistantReplyLine(code: .partial)),
            .search(searchCard),
            .review(reviewCard),
            .show(showCard),
            .show(ShowCard(type: .debts, query: ShowQuery(debtKind: .lent), day: "2026-12-15")),
            .drafts(DraftsCard(drafts: [draft, DraftPayload(id: UUID(), type: .goalDeposit, amount: 100, currency: "GEL", day: "2026-12-14", direction: .deposit, needsGoal: true)])),
            .change(ChangeCard(target: .payment(netflix), proposal: DraftPayload(id: netflix, type: .subscription, amount: Decimal(string: "12.99")), lines: [ChangeLine(field: .record(.amount), before: .money(MoneyValue(amount: Decimal(string: "9.99")!, code: "EUR")), after: .money(MoneyValue(amount: Decimal(string: "12.99")!, code: "EUR")))])),
            .change(ChangeCard(setting: .theme, value: "dark", lines: [ChangeLine(field: .setting(.theme), before: .text("light"), after: .text("dark"))])),
            .action(ActionCard(action: .pause, rows: [WriteTarget(ref: .payment(netflix), effect: .day("2026-12-16")), WriteTarget(ref: .plan(rent), isAlready: true)], isBulk: true, isEvery: true)),
            .action(ActionCard(action: .receive, rows: [WriteTarget(ref: .expected(plan: rent, day: "2026-12-10"))], day: "2026-12-12")),
            .action(ActionCard(action: .repeatToday, rows: [WriteTarget(ref: .spend(taxi), createID: UUID())], amount: Decimal(string: "45.5"), query: SearchQuery(words: ["такси"]))),
            .action(ActionCard(
                action: .change,
                rows: [WriteTarget(ref: .spend(taxi)), WriteTarget(ref: .spend(record))],
                isBulk: true,
                proposal: DraftPayload(id: card, type: .spend, clears: [.category]),
                excluded: [1],
                total: 230
            )),
            .change(ChangeCard(target: .spend(taxi), proposal: DraftPayload(id: taxi, type: .spend, clears: [.note]), lines: [ChangeLine(field: .record(.title), before: .text("Taxi"))])),
            .deletion(DeletionCard(type: .balance, rows: [WriteTarget(ref: .balanceRecord(record))], balanceBefore: MoneyValue(amount: 47_500, code: "GEL"), balanceAfter: MoneyValue(amount: 45_000, code: "GEL"))),
            .deletion(DeletionCard(type: .spend, rows: [WriteTarget(ref: .spend(taxi), name: "Такси"), WriteTarget(ref: .income(record))], isBulk: true, isNarrowed: true, isEvery: true, total: 57, query: SearchQuery(words: ["такси"], from: "2026-12-01"))),
            .link(LinkCard(screen: .entryCurrency)),
            .link(LinkCard(target: .expected(plan: rent, day: "2026-12-25"))),
            .link(LinkCard(screen: .categories, kind: .income)),
            .answer(AssistantAnswer(text: "В ноябре на «Кафе» ушло {f3}.", points: [AssistantPoint(kind: .category, title: "Кафе", text: "{f6} против {f7}")], values: ["f3": .money(MoneyValue(amount: 412, code: "GEL")), "f6": .ratio(Decimal(string: "1.3")!), "f7": .count(18)], describes: [card])),
            .notice
        ]
    }
    
    private var searchCard: SearchCard {
        SearchCard(
            edition: 1,
            query: SearchQuery(intent: .compare, kinds: [.spending], categoryIDs: [cafe], minAmount: Decimal(string: "0.1"), group: .category, preset: .lastMonth),
            day: "2026-12-15",
            baseCode: "GEL",
            total: Decimal(string: "412.0001")!,
            count: 18,
            recordCount: 64,
            income: Decimal(string: "1000.5"),
            comparison: SearchComparison(from: "2026-10-01", to: "2026-10-31", total: Decimal(string: "268.5")!),
            groups: [SearchGroupLine(key: cafe.uuidString, label: "Кафе", total: 412, count: 18, compareTotal: Decimal(string: "268.5"))],
            records: [.spend(taxi), .charge(payment: netflix, day: "2026-11-05")],
            missingRates: 2
        )
    }
    
    private var reviewCard: ReviewCard {
        ReviewCard(
            month: "2026-11",
            day: "2026-12-15",
            baseCode: "GEL",
            months: [ReviewMonth(start: "2026-11", income: 5_000, outgoing: Decimal(string: "3200.75")!, setAside: 300, excludedCount: 1, amounts: [ReviewAmount(kind: .expense, categoryID: rent, amount: 1_200), ReviewAmount(kind: .spending, amount: Decimal(string: "99.99")!)])]
        )
    }
    
    private var showCard: ShowCard {
        ShowCard(
            edition: 2,
            type: .payments,
            target: .payment(netflix),
            query: ShowQuery(kinds: [.subscription], from: "2026-12-01", to: "2026-12-31", date: "2027-01-31", days: 7, amount: MoneyValue(amount: 200, code: "EUR"), toCurrency: "USD", sort: .smallest, limit: 3, minAmount: MoneyValue(amount: 5, code: "USD"), maxAmount: MoneyValue(amount: 20, code: "USD"), mode: .stillToPay, period: .month),
            day: "2026-12-15",
            figures: [
                CardFigure(key: .total, value: .money(MoneyValue(amount: Decimal(string: "45.99")!, code: "GEL"))),
                CardFigure(key: .chargesLeft, value: .count(3)),
                CardFigure(key: .status, value: .text("paused")),
                CardFigure(key: .nextCharge, value: .day("2026-12-20")),
                CardFigure(key: .yield, value: .percent(7)),
                CardFigure(key: .expected, value: .period(from: "2026-12-01", to: "2026-12-31")),
                CardFigure(key: .deadline, value: .month("2027-06"))
            ],
            items: [.payment(netflix), .goal(card), .ledgerEntry(record)],
            isBalanceOff: true
        )
    }
    
    private func stored(_ payload: AssistantPayload) throws -> AssistantPayload {
        AssistantPayload(jsonString: try payload.jsonString())
    }
    
    @Test func everyKindSurvivesARoundTrip() throws {
        for sample in samples {
            #expect(try stored(sample) == sample)
        }
    }
    
    @Test func unknownKindsAndBrokenDocumentsBecomeNotices() throws {
        let broken = [
            #"{"poll":{"question":"?"}}"#,
            "{",
            "",
            "[]",
            #"{"search":5}"#,
            #"{"show":{"type":"weather","day":"2026-12-15"}}"#,
            #"{"question":{"origin":"typed"}}"#,
            #"{"answer":{"text":"x","points":[],"values":{"f1":{"temperature":3}},"describes":[]}}"#
        ]
        
        for json in broken {
            #expect(AssistantPayload(jsonString: json) == .notice)
        }
        #expect(AssistantPayload(jsonString: #"{"notice":{}}"#) == .notice)
        #expect(try AssistantPayload.notice.jsonString() == #"{"notice":{}}"#)
    }
    
    @Test func missingNewerFieldsGetTheirDefaults() throws {
        let search = AssistantPayload(jsonString: #"{"search":{"query":{},"day":"2026-12-01","baseCode":"GEL","total":"10","count":3}}"#)
        let review = AssistantPayload(jsonString: #"{"review":{"month":"2026-11","day":"2026-12-01","baseCode":"GEL"}}"#)
        let show = AssistantPayload(jsonString: #"{"show":{"type":"goals","day":"2026-12-01","baseCode":"GEL"}}"#)
        let debts = AssistantPayload(jsonString: #"{"show":{"type":"debts","query":{"kinds":[],"from":"","to":"","days":0},"day":"2026-12-01"}}"#)
        let draft = AssistantPayload(jsonString: #"{"drafts":{"drafts":[{"id":"\#(cafe.uuidString)","type":"spend","amount":"15"}]}}"#)
        
        #expect(search == .search(SearchCard(query: SearchQuery(), day: "2026-12-01", baseCode: "GEL", total: 10, count: 3, recordCount: 3)))
        #expect(review == .review(ReviewCard(month: "2026-11", day: "2026-12-01", baseCode: "GEL")))
        #expect(show == .show(ShowCard(type: .goals, day: "2026-12-01")))
        #expect(debts == .show(ShowCard(type: .debts, day: "2026-12-01")))
        #expect(draft == .drafts(DraftsCard(drafts: [DraftPayload(id: cafe, type: .spend, amount: 15)])))
    }
    
    @Test func writeCardsOfAnOldChatStillOpen() {
        let row = #"{"done":true,"isAlready":false,"ref":{"spend":{"_0":"\#(taxi.uuidString)"}},"words":"Taxi 15 GEL"}"#
        let deletion = AssistantPayload(jsonString: #"{"deletion":{"isBulk":false,"isNarrowed":true,"rows":[\#(row)],"type":"spend"}}"#)
        let action = AssistantPayload(jsonString: #"{"action":{"action":"pause","isBulk":true,"isNarrowed":false,"rows":[\#(row)]}}"#)
        let target = WriteTarget(ref: .spend(taxi), words: "Taxi 15 GEL", done: true)
        
        #expect(deletion == .deletion(DeletionCard(type: .spend, rows: [target], isNarrowed: true)))
        #expect(action == .action(ActionCard(action: .pause, rows: [target], isBulk: true)))
    }
    
    @Test func aChangeCardOfAnOldChatKeepsItsFields() throws {
        let edit = #"{"change":{"done":false,"lines":[{"after":{"money":{"amount":"12.99","code":"EUR"}},"before":{"money":{"amount":"9.99","code":"EUR"}},"field":"amount"},{"after":{"day":"2027-12-15"},"field":"end_date"},{"after":{"text":"monthly"},"field":"cycle"}],"target":{"payment":{"_0":"\#(netflix.uuidString)"}},"value":""}}"#
        let setting = #"{"change":{"done":false,"lines":[{"after":{"percent":40},"before":{"percent":60},"field":"background_intensity"}],"setting":"background_intensity","value":"40"}}"#
        let old = try #require(Decimal(string: "9.99"))
        let new = try #require(Decimal(string: "12.99"))
        let editCard = AssistantPayload.change(ChangeCard(target: .payment(netflix), lines: [
            ChangeLine(field: .record(.amount), before: .money(MoneyValue(amount: old, code: "EUR")), after: .money(MoneyValue(amount: new, code: "EUR"))),
            ChangeLine(field: .record(.endDate), after: .day("2027-12-15")),
            ChangeLine(field: .record(.cycle), after: .text("monthly"))
        ]))
        let settingCard = AssistantPayload.change(ChangeCard(setting: .backgroundIntensity, value: "40", lines: [
            ChangeLine(field: .setting(.backgroundIntensity), before: .percent(60), after: .percent(40))
        ]))
        
        #expect(AssistantPayload(jsonString: edit) == editCard)
        #expect(AssistantPayload(jsonString: setting) == settingCard)
        #expect(try editCard.jsonString() == edit)
        #expect(try settingCard.jsonString() == setting)
    }
    
    @Test func readCardsCarryTheirEdition() throws {
        var search = searchCard
        search.edition = 3
        
        #expect(try stored(.search(search)) == .search(search))
        #expect(try stored(.review(reviewCard)) == .review(reviewCard))
        #expect(reviewCard.edition == 0)
        #expect(try stored(.show(showCard)) == .show(showCard))
    }
    
    @Test func onlyReadCardsHaveAnEdition() {
        var search = searchCard
        search.edition = 3
        
        #expect(AssistantPayload.search(search).edition == 3)
        #expect(AssistantPayload.review(reviewCard).edition == 0)
        #expect(AssistantPayload.show(showCard).edition == 2)
        #expect(AssistantPayload.drafts(DraftsCard(drafts: [draft])).edition == nil)
        #expect(AssistantPayload.notice.edition == nil)
    }
    
    @Test func anAnswerWithoutTextAndPointsAndANoticeAreNotShown() {
        let question = AssistantPayload.question(AssistantQuestion(text: "Сколько на кафе?"))
        let words = AssistantPayload.answer(AssistantAnswer(text: "Всё хорошо", points: [], values: [:], describes: []))
        let points = AssistantPayload.answer(AssistantAnswer(text: "", points: [AssistantPoint(kind: .tip, title: "Кафе", text: "Реже")], values: [:], describes: []))
        let empty = AssistantPayload.answer(AssistantAnswer(text: " \n", points: [], values: [:], describes: []))
        let card = AssistantPayload.link(LinkCard(screen: .account))
        let all = [question, words, points, empty, card, .notice]
        
        #expect(all.map(\.isShown) == [true, true, true, false, true, false])
        #expect(all.map(\.isQuestion) == [true, false, false, false, false, false])
        #expect(all.map(\.isCard) == [false, false, false, false, true, false])
    }
    
    @Test func moneyAndRatiosStayExactDecimalStrings() throws {
        let sum = Decimal(string: "0.1")! + Decimal(string: "0.2")!
        let large = Decimal(string: "12345678901234.5678")!
        let payload = AssistantPayload.answer(AssistantAnswer(text: "{f1} {f2}", points: [], values: ["f1": .money(MoneyValue(amount: large, code: "GEL")), "f2": .ratio(sum)], describes: []))
        let json = try payload.jsonString()
        
        #expect(json.contains(#""amount":"12345678901234.5678""#))
        #expect(json.contains(#""ratio":"0.3""#))
        #expect(try stored(payload) == payload)
        #expect(try stored(.search(searchCard)) == .search(searchCard))
    }
    
    @Test func bytesAreStableWithSortedKeys() throws {
        let link = AssistantPayload.link(LinkCard(screen: .entryCurrency, kind: .income))
        
        #expect(try AssistantPayload.reply(AssistantReplyLine(code: .partial)).jsonString() == #"{"reply":{"code":"partial"}}"#)
        #expect(try link.jsonString() == #"{"link":{"kind":"income","screen":"entry_currency"}}"#)
        for sample in samples {
            #expect(try sample.jsonString() == sample.jsonString())
        }
    }
    
    @Test func doneRowsKeepTheirIdsTheirWordsAndTheMark() throws {
        let proposal = draft
        let done = proposal.markedDone
        let row = WriteTarget(ref: .spend(taxi), createID: record, isAlready: true, effect: .day("2026-12-16"), words: "Taxi 15 GEL", name: "Taxi")
        let change = ChangeCard(target: .payment(netflix), proposal: proposal, value: "x", lines: [ChangeLine(field: .record(.amount), after: .count(1))])
        let setting = ChangeCard(setting: .accent, value: "teal", lines: [ChangeLine(field: .setting(.accent), after: .text("teal"))])
        let json = try AssistantPayload.drafts(DraftsCard(drafts: [done])).jsonString()
        
        #expect(done == DraftPayload(id: proposal.id, type: .subscription, done: true))
        #expect(!json.contains("Netflix"))
        #expect(!json.contains("12.99"))
        #expect(row.markedDone == WriteTarget(ref: .spend(taxi), createID: record, words: "Taxi 15 GEL", name: "Taxi", done: true))
        #expect(change.markedDone == ChangeCard(target: .payment(netflix), done: true))
        #expect(setting.markedDone == ChangeCard(setting: .accent, done: true))
        #expect(try stored(.drafts(DraftsCard(drafts: [done]))) == .drafts(DraftsCard(drafts: [done])))
        #expect(try stored(.change(change.markedDone)) == .change(change.markedDone))
        #expect(try stored(.action(ActionCard(action: .repeatToday, rows: [row.markedDone]))) == .action(ActionCard(action: .repeatToday, rows: [row.markedDone])))
    }
    
    @Test func onlyAPlainExpenseIsOneTap() {
        let plain = DraftPayload(id: UUID(), type: .spend, title: "Такси", amount: 15, currency: "GEL", day: "2026-12-15")
        var marked = plain
        marked.marks = [.amount]
        var duplicate = plain
        duplicate.duplicate = "Такси"
        
        #expect(plain.isPlainExpense)
        #expect(!marked.isPlainExpense)
        #expect(!duplicate.isPlainExpense)
        #expect(!draft.isPlainExpense)
    }
    
    @Test func theTurnStateSurvivesARoundTrip() throws {
        let plan = AssistantPlan(ops: [AssistantOp(kind: .show, type: "payments", kinds: [.subscription], mode: .stillToPay, period: .month), AssistantOp(kind: .edit, type: "goal", ref: 1, clear: [.deadline], fields: DraftFields(amount: "500", unsure: [.amount]))], text: "Готово.")
        let state = AssistantTurnState(
            planCallID: "6f1f8a52-4c1e-4a57-9d3e-2b6f0c9a1d10",
            planBody: Data(#"{"v":1}"#.utf8),
            startedAt: Date(timeIntervalSince1970: 1_765_800_000),
            plan: plan,
            stepBody: Data(#"{"v":1,"task":"chat_answer"}"#.utf8),
            stepStartedAt: Date(timeIntervalSince1970: 1_765_800_030),
            maps: ContextMaps(categories: [1: cafe], payments: [3: netflix], goals: [1: card]),
            values: ["f1": .money(MoneyValue(amount: 412, code: "GEL")), "d2": .day("2026-12-14")],
            failure: .expired,
            describes: [DescribedCard(id: card, edition: 2), DescribedCard(id: record, edition: 0)],
            isReview: true
        )
        let first = AssistantTurnState(planCallID: "id", planBody: Data(), startedAt: Date(timeIntervalSince1970: 0), maps: ContextMaps())
        
        #expect(try JSONDecoder().decode(AssistantTurnState.self, from: JSONEncoder().encode(state)) == state)
        #expect(try JSONDecoder().decode(AssistantTurnState.self, from: JSONEncoder().encode(first)) == first)
    }
    
    @Test func aStoredFailureKeepsItsTextAndAnUnknownOneStillOpens() throws {
        var state = AssistantTurnState(planCallID: "id", planBody: Data(), startedAt: Date(timeIntervalSince1970: 0), maps: ContextMaps())
        state.failure = .alreadyDone
        let json = String(decoding: try JSONEncoder().encode(state), as: UTF8.self)
        let newer = json.replacingOccurrences(of: "already_done", with: "too_many_chats")
        
        #expect(json.contains(#""failure":"already_done""#))
        #expect(try JSONDecoder().decode(AssistantTurnState.self, from: Data(json.utf8)).failure == .alreadyDone)
        #expect(try JSONDecoder().decode(AssistantTurnState.self, from: Data(newer.utf8)).failure == .unknown)
        #expect(try JSONDecoder().decode(AssistantTurnState.self, from: Data(newer.utf8)).planCallID == "id")
    }
}
