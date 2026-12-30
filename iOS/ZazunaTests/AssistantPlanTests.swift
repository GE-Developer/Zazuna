//
//  AssistantPlanTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AssistantPlanTests {
    private let maps = ContextMaps(
        categories: [1: UUID(), 2: UUID()],
        payments: [1: UUID(), 2: UUID()],
        plans: [1: UUID()],
        goals: [1: UUID()],
        debts: [1: UUID()],
        assets: [1: UUID()]
    )
    
    private let serverOp = #"""
    {"op":"act","action":"pause","type":"subscription","pick":"largest","intent":"","kinds":[],"ref":0,"refs":[],"all":false,
     "categories":[],"payments":[],"words":[],"except":false,"from":"","to":"","span":"","compare_from":"","compare_to":"","date":"","month":"","days":0,
     "min_amount":"","max_amount":"","amount":"","currency":"","to_currency":"","sort":"","limit":0,"skip":0,"group":"none","mode":"","period":"",
     "screen":"","setting":"","value":"","direction":"","clear":[],"replace":false,"records":[],"fields":{"type":"","title":"","note":"","amount":"",
     "saved":"","currency":"","date":"","end_date":"","deadline":"","due_date":"","cycle":"","category":0,"code":"","goal":0,"asset":0,"debt":0,
     "direction":"","reminder":"","unsure":[]}}
    """#
    
    private func plan(_ json: String) throws -> AssistantPlan {
        try JSONDecoder().decode(AssistantPlan.self, from: Data(json.utf8))
    }
    
    private func normalized(_ ops: [String], maps: ContextMaps? = nil) throws -> AssistantPlan {
        AssistantPlanNormalizer.normalize(try plan(#"{"ops":["# + ops.joined(separator: ",") + #"],"text":""}"#), maps: maps ?? self.maps)
    }
    
    private func only(_ op: String) throws -> AssistantOp? {
        try normalized([op]).ops.first
    }
    
    private func decoded(_ field: String, _ value: String, op: String = "search") throws -> AssistantOp {
        try #require(try plan(#"{"ops":[{"op":"\#(op)","\#(field)":"\#(value)"}],"text":""}"#).ops.first)
    }
    
    private func record(_ field: String, _ value: String) throws -> DraftFields {
        let op = #"{"op":"add","records":[{"type":"spend","\#(field)":"\#(value)"}]}"#
        return try #require(try plan(#"{"ops":["# + op + "]}").ops.first?.records.first)
    }
    
    // MARK: - Plan
    
    @Test func aServerPlanDecodesIntoTypedOps() throws {
        let decoded = try plan(#"{"ops":["# + serverOp + #"],"text":" Ставлю на паузу. "}"#)
        let op = try #require(decoded.ops.first)
        let normalized = AssistantPlanNormalizer.normalize(decoded, maps: maps)
        
        #expect(op.kind == .act)
        #expect(op.action == .pause)
        #expect(op.targetType == .subscription)
        #expect(op.showType == nil)
        #expect(op.pick == .largest)
        #expect(op.intent == OpIntent.none)
        #expect(op.span == nil)
        #expect(op.sort == nil)
        #expect(op.mode == nil)
        #expect(op.screen == nil)
        #expect(op.setting == nil)
        #expect(op.direction == nil)
        #expect(op.fields == DraftFields())
        #expect(normalized.ops == [AssistantOp(kind: .act, type: "subscription", action: .pause, pick: .largest)])
        #expect(normalized.text == "Ставлю на паузу.")
    }
    
    @Test func aPlanWithoutOpsKeepsItsText() throws {
        #expect(AssistantPlanNormalizer.normalize(try plan(#"{"ops":[],"text":"Привет! Чем помочь?"}"#), maps: maps) == AssistantPlan(text: "Привет! Чем помочь?"))
        #expect(try plan("{}") == AssistantPlan())
        #expect(try plan(#"{"ops":"x","text":7}"#) == AssistantPlan())
    }
    
    @Test func unknownOpsAreDroppedAndTheRestKept() throws {
        let decoded = try plan(#"{"ops":[{"op":"dance"},{"intent":"total"},5,{"op":"review","month":"2026-11"}]}"#)
        
        #expect(decoded.ops == [AssistantOp(kind: .review, month: "2026-11")])
        #expect(decoded.leftOut == 3)
    }
    
    @Test func whatTheServerLeftOutIsReadLeniently() throws {
        #expect(try plan(#"{"ops":[],"left_out":2}"#).leftOut == 2)
        #expect(try plan(#"{"ops":[]}"#).leftOut == 0)
        #expect(try plan(#"{"ops":[],"left_out":"two"}"#).leftOut == 0)
        #expect(try plan(#"{"ops":[{"op":"dance"}],"left_out":2}"#).leftOut == 3)
    }
    
    @Test func whatDoesNotFitIsCounted() throws {
        let review = #"{"op":"review"}"#
        let records = Array(repeating: #"{"type":"spend","title":"Coffee","amount":"3"}"#, count: 13).joined(separator: ",")
        
        #expect(try normalized(Array(repeating: review, count: 8)).leftOut == 2)
        #expect(try normalized([review, #"{"op":"delete","type":"settings"}"#]).leftOut == 1)
        #expect(try normalized([#"{"op":"add","records":["# + records + "]}"]).leftOut == 3)
        #expect(try normalized([review]).leftOut == 0)
    }
    
    @Test func unknownValuesFallBackToDefaultsAndExtraFieldsAreIgnored() throws {
        let json = #"""
        {"surprise":true,"ops":[{"op":"search","intent":"why","pick":"best","group":"decade","kinds":["food","one_time"],"sort":"best","span":"ages",
         "mode":"cheap","period":"decade","screen":"moon","setting":"volume","direction":"up","action":"dance","days":"7","ref":"x","limit":"3",
         "refs":"x","clear":["name","note"],"words":["такси"],"unknown":{"deep":[1,2]}}]}
        """#
        let op = try #require(try plan(json).ops.first)
        
        #expect(op == AssistantOp(kind: .search, kinds: [.spending], words: ["такси"], clear: [.note]))
    }
    
    // MARK: - Server enums
    
    @Test func everyOpAndActionOfTheServerDecodes() throws {
        let ops: [(String, OpKind)] = [
            ("search", .search), ("review", .review), ("show", .show), ("add", .add), ("edit", .edit), ("act", .act), ("delete", .delete), ("open", .open)
        ]
        let actions: [(String, ActKind)] = [
            ("pause", .pause), ("resume", .resume), ("mark_paid", .markPaid), ("receive", .receive), ("skip", .skip), ("unskip", .unskip),
            ("complete", .complete), ("reopen", .reopen), ("repeat", .repeatToday), ("adjust_balance", .adjustBalance)
        ]
        let intents: [(String, OpIntent)] = [("", .none), ("total", .total), ("find", .find), ("compare", .compare), ("explain", .explain), ("list", .list)]
        
        for (code, kind) in ops {
            #expect(try plan(#"{"ops":[{"op":"\#(code)"}]}"#).ops.first?.kind == kind, "\(code)")
        }
        for (code, action) in actions {
            #expect(try decoded("action", code, op: "act").action == action, "\(code)")
        }
        for (code, intent) in intents {
            #expect(try decoded("intent", code).intent == intent, "\(code)")
        }
    }
    
    @Test func everyTypeOfTheServerDecodes() throws {
        let shows: [(String, ShowType)] = [
            ("payments", .payments), ("plans", .plans), ("expected", .expected), ("upcoming", .upcoming), ("goals", .goals), ("debts", .debts),
            ("assets", .assets), ("balance", .balance), ("categories", .categories), ("settings", .settings), ("imports", .imports),
            ("outlook", .outlook), ("worth", .worth), ("rate", .rate), ("signals", .signals)
        ]
        let targets: [(String, TargetType)] = [
            ("spend", .spend), ("income", .income), ("subscription", .subscription), ("bill", .bill), ("regular_income", .regularIncome),
            ("goal", .goal), ("goal_move", .goalMove), ("debt", .debt), ("repayment", .repayment), ("asset", .asset),
            ("ledger_entry", .ledgerEntry), ("balance", .balance), ("category", .category), ("import", .imports), ("settings", .settings)
        ]
        
        for (code, type) in shows {
            #expect(try only(#"{"op":"show","type":"\#(code)"}"#)?.showType == type, "\(code)")
        }
        for (code, type) in targets {
            #expect(try only(#"{"op":"open","type":"\#(code)"}"#)?.targetType == type, "\(code)")
        }
        #expect(Set(shows.map(\.1)) == Set(ShowType.allCases))
    }
    
    @Test func everySearchWordOfTheServerDecodes() throws {
        let picks: [(String, PickKind)] = [("none", .none), ("largest", .largest), ("smallest", .smallest), ("newest", .newest), ("oldest", .oldest)]
        let kinds: [(String, CategoryKind)] = [("one_time", .spending), ("subscription", .subscription), ("bill", .expense), ("income", .income)]
        let spans: [(String, OpSpan?)] = [("", nil), ("all", .all), ("recent", .recent), ("since_income", .sinceIncome)]
        let sorts: [(String, SearchSort?)] = [
            ("", nil), ("newest", .newest), ("oldest", .oldest), ("largest", .largest), ("smallest", .smallest), ("frequent", .frequent)
        ]
        let groups: [(String, SearchGrouping)] = [
            ("none", .none), ("category", .category), ("month", .month), ("place", .place), ("day", .day), ("week", .week), ("weekday", .weekday)
        ]
        let modes: [(String, CostMode?)] = [("", nil), ("average", .timeAdjusted), ("left", .stillToPay), ("paid", .billedSoFar)]
        let periods: [(String, CostPeriod?)] = [("", nil), ("day", .day), ("week", .week), ("month", .month), ("year", .year)]
        
        for (code, pick) in picks {
            #expect(try decoded("pick", code).pick == pick, "\(code)")
        }
        for (code, kind) in kinds {
            #expect(try plan(#"{"ops":[{"op":"search","kinds":["\#(code)"]}]}"#).ops.first?.kinds == [kind], "\(code)")
        }
        for (code, span) in spans {
            #expect(try decoded("span", code).span == span, "\(code)")
        }
        for (code, sort) in sorts {
            #expect(try decoded("sort", code).sort == sort, "\(code)")
        }
        for (code, group) in groups {
            #expect(try decoded("group", code).group == group, "\(code)")
        }
        for (code, mode) in modes {
            #expect(try decoded("mode", code).mode == mode, "\(code)")
        }
        for (code, period) in periods {
            #expect(try decoded("period", code).period == period, "\(code)")
        }
    }
    
    @Test func everyScreenSettingAndDirectionOfTheServerDecodes() throws {
        let screens: [(String, AssistantScreen)] = [
            ("trends", .trends), ("subscriptions", .subscriptions), ("bills", .bills), ("one_time", .oneTime), ("regular_income", .regularIncome),
            ("one_time_income", .oneTimeIncome), ("goals", .goals), ("assets", .assets), ("debts", .debts), ("lent", .lent), ("settings", .settings),
            ("account", .account), ("appearance", .appearance), ("language", .language), ("currency", .currency), ("entry_currency", .entryCurrency),
            ("data", .data), ("import", .imports), ("export", .export), ("paywall", .paywall), ("categories", .categories), ("balance", .balance),
            ("compare", .compare), ("new_expense", .newExpense), ("about", .about), ("privacy", .privacy), ("terms", .terms)
        ]
        let settings: [(String, SettingKey)] = [
            ("name", .name), ("theme", .theme), ("accent", .accent), ("app_icon", .appIcon), ("background_animation", .backgroundAnimation),
            ("background_intensity", .backgroundIntensity), ("haptics", .haptics), ("balance", .balance), ("language", .language),
            ("main_currency", .mainCurrency), ("entry_currency", .entryCurrency)
        ]
        let directions: [(String, MoveDirection)] = [
            ("deposit", .deposit), ("withdrawal", .withdrawal), ("income", .income), ("expense", .expense), ("borrowed", .borrowed), ("lent", .lent)
        ]
        
        for (code, screen) in screens {
            #expect(try only(#"{"op":"open","screen":"\#(code)"}"#)?.screen == screen, "\(code)")
        }
        for (code, setting) in settings {
            #expect(try only(#"{"op":"edit","type":"settings","setting":"\#(code)","value":"x"}"#)?.setting == setting, "\(code)")
        }
        for (code, direction) in directions {
            #expect(try decoded("direction", code).direction == direction, "\(code)")
        }
    }
    
    @Test func everyRecordWordOfTheServerDecodes() throws {
        let types: [(String, DraftType)] = [
            ("spend", .spend), ("income", .income), ("subscription", .subscription), ("bill", .bill), ("regular_income", .regularIncome),
            ("goal_deposit", .goalDeposit), ("goal_withdrawal", .goalWithdrawal), ("new_goal", .newGoal), ("debt", .debt), ("repayment", .repayment),
            ("asset", .asset), ("ledger_entry", .ledgerEntry), ("category", .category)
        ]
        let cleared: [(String, DraftField)] = [
            ("note", .note), ("amount", .amount), ("category", .category), ("end_date", .endDate), ("deadline", .deadline), ("due_date", .dueDate)
        ]
        let fields: [(String, DraftField)] = cleared + [
            ("title", .title), ("saved", .saved), ("currency", .currency), ("date", .date), ("cycle", .cycle), ("code", .code), ("goal", .goal),
            ("asset", .asset), ("debt", .debt), ("direction", .direction), ("reminder", .reminder)
        ]
        
        for (code, type) in types {
            #expect(try only(#"{"op":"add","records":[{"type":"\#(code)"}]}"#)?.records.first?.type == type, "\(code)")
        }
        for (code, field) in cleared {
            #expect(try plan(#"{"ops":[{"op":"edit","clear":["\#(code)"]}]}"#).ops.first?.clear == [field], "\(code)")
        }
        for (code, field) in fields {
            #expect(try plan(#"{"ops":[{"op":"add","records":[{"type":"spend","unsure":["\#(code)"]}]}]}"#).ops.first?.records.first?.unsure == [field], "\(code)")
        }
        for cycle in ["daily", "weekly", "biweekly", "monthly", "quarterly", "semiannual", "yearly"] {
            #expect(BillingCycle(rawValue: try record("cycle", cycle).cycle) != nil, "\(cycle)")
        }
        for code in ["one_time", "subscription", "bill", "income"] {
            #expect(KindCode(rawValue: try record("code", code).code) != nil, "\(code)")
        }
    }
    
    @Test func theNewFieldsOfAnOpDecode() throws {
        let op = try only(#"""
        {"op":"search","words":["такси"],"except":true,"span":"all","sort":"largest","limit":5,"skip":5,"currency":"EUR","to_currency":"USD","replace":true}
        """#)
        
        #expect(op == AssistantOp(
            kind: .search, words: ["такси"], except: true, span: .all, currency: "EUR", toCurrency: "USD", sort: .largest, limit: 5, skip: 5, replace: true
        ))
    }
    
    @Test func costModeCodesMapBothWays() throws {
        let left = try only(#"{"op":"show","type":"payments","mode":"left"}"#)
        let encoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(try #require(left))) as? [String: Any]
        
        #expect(left?.mode == .stillToPay)
        #expect(encoded?["mode"] as? String == "left")
    }
    
    // MARK: - Rules
    
    @Test func pickWithAllIsDropped() throws {
        let all = try only(#"{"op":"act","action":"pause","type":"subscription","all":true,"pick":"largest"}"#)
        let one = try only(#"{"op":"delete","type":"spend","pick":"newest","words":["такси"]}"#)
        
        #expect(all?.all == true)
        #expect(all?.pick == PickKind.none)
        #expect(one?.pick == .newest)
    }
    
    @Test func categoryImportAndSettingsDeletesAreDropped() throws {
        #expect(try only(#"{"op":"delete","type":"category","ref":1}"#) == nil)
        #expect(try only(#"{"op":"delete","type":"import"}"#) == nil)
        #expect(try only(#"{"op":"delete","type":"settings"}"#) == nil)
        #expect(try only(#"{"op":"delete","type":"spend","words":["такси"],"date":"2026-12-14","all":true}"#)?.all == true)
        #expect(try only(#"{"op":"delete","type":"balance","pick":"newest"}"#)?.pick == .newest)
    }
    
    @Test func aSettingNeedsAKnownNameAndAValue() throws {
        #expect(try only(#"{"op":"edit","type":"settings","setting":"currency","value":"USD"}"#) == nil)
        #expect(try only(#"{"op":"edit","type":"settings","setting":"theme","value":""}"#) == nil)
        #expect(try only(#"{"op":"edit","type":"import"}"#) == nil)
        #expect(try only(#"{"op":"edit","type":""}"#) == nil)
        #expect(try only(#"{"op":"edit","type":"settings","setting":"main_currency","value":"USD"}"#)?.setting == .mainCurrency)
    }
    
    @Test func typesThatDoNotFitTheActionAreDropped() throws {
        #expect(try only(#"{"op":"act","action":"pause","type":"spend"}"#) == nil)
        #expect(try only(#"{"op":"act","action":"mark_paid","type":"goal"}"#) == nil)
        #expect(try only(#"{"op":"act","action":"dance","type":"goal"}"#) == nil)
        #expect(try only(#"{"op":"act","action":"change","type":"spend"}"#) == nil)
        #expect(try only(#"{"op":"act","type":"goal"}"#) == nil)
        #expect(try only(#"{"op":"show","type":"debt"}"#) == nil)
        #expect(try only(#"{"op":"open"}"#) == nil)
        #expect(try only(#"{"op":"add","records":[]}"#) == nil)
        #expect(try only(#"{"op":"act","action":"receive","type":"regular_income","ref":1,"amount":"3500"}"#)?.amount == "3500")
        #expect(try only(#"{"op":"act","action":"repeat","type":"ledger_entry","ref":1,"direction":"income"}"#)?.direction == .income)
        #expect(try only(#"{"op":"show","type":"debts","direction":"lent"}"#)?.direction == .lent)
        #expect(try only(#"{"op":"act","action":"adjust_balance","type":"balance","amount":"47500"}"#)?.action == .adjustBalance)
    }
    
    @Test func capsHold() throws {
        let many = ContextMaps(payments: Dictionary(uniqueKeysWithValues: (1...15).map { ($0, UUID()) }))
        let ops = (0..<8).map { _ in #"{"op":"review","month":"2026-11"}"# }
        let refs = #"[15,1,1,99,0,2,3,4,5,6,7,8,9,10,11]"#
        let records = (0..<12).map { #"{"type":"spend","title":"Кофе","amount":"4.50","category":\#($0)}"# }.joined(separator: ",")
        let paused = try normalized([#"{"op":"act","action":"pause","type":"subscription","refs":"# + refs + "}"], maps: many).ops.first
        let added = try only(#"{"op":"add","records":["# + records + "]}")
        
        #expect(try normalized(ops).ops.count == 6)
        #expect(paused?.refs == [15, 1, 2, 3, 4, 5, 6, 7, 8, 9])
        #expect(added?.records.count == 10)
        #expect(added?.records.map(\.category) == [0, 1, 2, 0, 0, 0, 0, 0, 0, 0])
    }
    
    @Test func numbersOutsideTheContextListsAreNone() throws {
        let paused = try only(#"{"op":"act","action":"pause","type":"subscription","ref":5,"refs":[0,1,7]}"#)
        let search = try only(#"{"op":"search","intent":"total","categories":[0,1,9,1],"payments":[0,2,7]}"#)
        let spend = try only(#"{"op":"delete","type":"spend","ref":1,"refs":[1]}"#)
        let goal = try only(#"{"op":"act","action":"complete","type":"goal","ref":1}"#)
        let move = try only(#"{"op":"add","records":[{"type":"goal_deposit","amount":"100","goal":3,"category":1}]}"#)
        let debt = try only(#"{"op":"edit","type":"debt","ref":1,"fields":{"type":"","amount":"900","debt":4,"asset":1}}"#)
        
        #expect(paused?.ref == 0)
        #expect(paused?.refs == [1])
        #expect(search?.categories == [1])
        #expect(search?.payments == [2])
        #expect(spend?.ref == 0)
        #expect(spend?.refs.isEmpty == true)
        #expect(goal?.ref == 1)
        #expect(move?.records.first?.goal == 0)
        #expect(move?.records.first?.category == 1)
        #expect(debt?.fields?.amount == "900")
        #expect(debt?.fields?.debt == 0)
        #expect(debt?.fields?.asset == 1)
    }
    
    @Test func recordsNeedAKnownTypeAndFieldsBelongToEdits() throws {
        let added = try only(#"{"op":"add","records":[{"type":"chat","amount":"5"},{"type":"spend","title":"Кофе","amount":"4.50","unsure":["amount"]}],"fields":{"type":"","amount":"1"}}"#)
        let search = try only(#"{"op":"search","intent":"find","records":[{"type":"spend","title":"x"}],"fields":{"type":"","title":"x"}}"#)
        
        #expect(added?.records == [DraftFields(type: .spend, title: "Кофе", amount: "4.50", unsure: [.amount])])
        #expect(added?.fields == nil)
        #expect(search?.records.isEmpty == true)
        #expect(search?.fields == nil)
        #expect(try only(#"{"op":"add","records":[{"type":"debt","title":"Кредит","amount":"5000","code":"carLoan","due_date":"2027-06-01","reminder":"same_day"}]}"#)?.records.first?.dueDate == "2027-06-01")
    }
    
    @Test func aNormalizedPlanSurvivesStorage() throws {
        let decoded = try plan(#"{"text":"Вот траты.","ops":["# + [
            #"{"op":"search","intent":"compare","kinds":["one_time","bill"],"categories":[1],"words":["такси"],"except":true,"from":"2026-11-01","to":"2026-11-30","compare_from":"2026-10-01","compare_to":"2026-10-31","min_amount":"5.5","group":"weekday","sort":"largest","limit":3,"skip":3,"span":"recent"}"#,
            #"{"op":"add","records":[{"type":"subscription","title":"Netflix","amount":"12.99","currency":"USD","cycle":"monthly","reminder":"one_day","unsure":["cycle","amount"],"category":1}]}"#,
            #"{"op":"edit","type":"subscription","ref":1,"replace":true,"clear":["note","due_date"],"fields":{"type":"","amount":"15.49","end_date":"2027-01-01"}}"#,
            #"{"op":"show","type":"payments","mode":"paid","period":"year","kinds":["subscription"]}"#,
            #"{"op":"edit","type":"settings","setting":"app_icon","value":"dark"}"#,
            #"{"op":"show","type":"rate","currency":"USD","to_currency":"EUR"}"#
        ].joined(separator: ",") + "]}")
        let plan = AssistantPlanNormalizer.normalize(decoded, maps: maps)
        
        #expect(plan.ops.count == 6)
        #expect(plan.text == "Вот траты.")
        #expect(try JSONDecoder().decode(AssistantPlan.self, from: JSONEncoder().encode(plan)) == plan)
    }
    
    @Test func stepWordsIgnoreOpsAndKeepKnownPointKinds() throws {
        let json = #"{"text":"В ноябре на «Кафе» ушло {f1}.","points":[{"kind":"weird","title":"Кафе","text":"{f2}"},{"kind":"goal","title":"Отпуск","text":"В срок."},7],"ops":[{"op":"delete","type":"spend"}]}"#
        let words = try JSONDecoder().decode(AssistantWords.self, from: Data(json.utf8))
        let empty = try JSONDecoder().decode(AssistantWords.self, from: Data("{}".utf8))
        
        #expect(words.text == "В ноябре на «Кафе» ушло {f1}.")
        #expect(words.points == [AssistantPoint(kind: .tip, title: "Кафе", text: "{f2}"), AssistantPoint(kind: .goal, title: "Отпуск", text: "В срок.")])
        #expect(empty.text.isEmpty)
        #expect(empty.points.isEmpty)
    }
}
