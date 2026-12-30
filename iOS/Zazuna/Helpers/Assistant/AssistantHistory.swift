//
//  AssistantHistory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AssistantHistory {
    private static let turnLimit = 4
    private static let questionLimit = 500
    private static let answerLimit = 1_000
    private static let nameLimit = 5
    private static let nothingFound = "nothing found"
    private static let saidLabel = "said: "
    private static let separator = " | "
    
    static func items(of messages: [AssistantMessage], snapshot: AssistantSnapshot) -> [AssistantHistoryItem] {
        turns(of: messages).suffix(turnLimit).flatMap { turn in
            items(question: turn.question, payloads: turn.payloads, snapshot: snapshot)
        }
    }
    
    // MARK: - Turns
    
    private static func turns(of messages: [AssistantMessage]) -> [(question: String, payloads: [AssistantPayload])] {
        messages.reduce(into: []) { turns, message in
            if case .question(let question) = message.payload {
                turns.append((question.text, []))
            } else if !turns.isEmpty {
                turns[turns.count - 1].payloads.append(message.payload)
            }
        }
    }
    
    private static func items(question: String, payloads: [AssistantPayload], snapshot: AssistantSnapshot) -> [AssistantHistoryItem] {
        let user = AssistantHistoryItem(role: .user, text: head(of: question.trimmingCharacters(in: .whitespacesAndNewlines), limit: questionLimit))
        let answer = tail(of: said(payloads, snapshot: snapshot), limit: answerLimit - saidLabel.utf16.count)
        let said = answer.isEmpty ? "" : saidLabel + answer
        let summaries = payloads.compactMap { summary(of: $0, snapshot: snapshot) }.joined(separator: separator)
        let room = said.isEmpty ? answerLimit : answerLimit - said.utf16.count - separator.utf16.count
        let text = [said, head(of: summaries, limit: max(room, 0))].filter { !$0.isEmpty }.joined(separator: separator)
        return text.isEmpty ? [user] : [user, AssistantHistoryItem(role: .app, text: text)]
    }
    
    private static func said(_ payloads: [AssistantPayload], snapshot: AssistantSnapshot) -> String {
        let formatter = FactFormatter(locale: snapshot.locale, calendar: snapshot.calendar)
        let texts = payloads.flatMap { payload -> [String] in
            guard case .answer(let answer) = payload else { return [] }
            return ([answer.text] + answer.points.flatMap { [$0.title, $0.text] }).map { text in
                let filled = TokenText.plain(TokenText.segments(text, values: answer.values, formatter: formatter))
                return AIText.clean(TokenText.withoutMarks(filled), limit: .max)
            }
        }
        return texts.filter { !$0.isEmpty }.joined(separator: " ")
    }
    
    private static func summary(of payload: AssistantPayload, snapshot: AssistantSnapshot) -> String? {
        switch payload {
        case .search(let card):
            return search(card, snapshot: snapshot)
        case .review(let card):
            return "review \(card.month)"
        case .show(let card):
            return show(card, snapshot: snapshot)
        case .drafts(let card):
            return "add " + drafts(card.drafts, snapshot: snapshot)
        case .change(let card):
            return change(card, snapshot: snapshot)
        case .action(let card):
            let outcomes = card.rows.map { outcome(of: $0, action: card.action, snapshot: snapshot) }
            let shown = targets(card.rows, query: card.query, snapshot: snapshot)
            let head = card.proposal.map { proposed($0, snapshot: snapshot) } ?? (card.action == .change ? "edit" : "act \(card.action.rawValue)")
            let parts = shown.names.isEmpty ? [head, shown.type, shown.words, shown.span] : ["\(head) \(shown.names)"]
            let amount = card.amount.map { "amount " + RecordWords.money($0, card.currencyCode ?? "") } ?? ""
            return line(parts + [amount], outcomes: card.rows.isEmpty ? [nothingFound] : outcomes)
        case .deletion(let card):
            let outcomes = card.rows.map { deletionOutcome(of: $0, snapshot: snapshot) }
            let records = listed(card.rows.compactMap { $0.words ?? RecordWords.text(of: $0.ref, snapshot: snapshot) })
            let head = "delete \(card.type.rawValue)"
            guard records.isEmpty else { return line(["\(head) \(records)"], outcomes: outcomes) }
            
            let shown = targets(card.rows, query: card.query, snapshot: snapshot)
            return line([head, shown.words, shown.span], outcomes: card.rows.isEmpty ? [nothingFound] : outcomes)
        case .link(let card):
            let place = card.screen?.rawValue ?? card.target.map { typeWord(of: $0, snapshot: snapshot) } ?? ""
            return line(["open \(place)", card.target.flatMap { name(of: $0, snapshot: snapshot) } ?? ""])
        case .reply(let reply):
            return reply.code == .unclear ? "could not answer" : "not everything fit"
        case .question, .answer, .notice:
            return nil
        }
    }
    
    // MARK: - Cards
    
    private static func search(_ card: SearchCard, snapshot: AssistantSnapshot) -> String {
        let query = card.query
        let day = snapshot.calendar.date(fromDay: card.day) ?? snapshot.today
        let compared = card.comparison.map { " vs " + period(from: $0.from, to: $0.to) } ?? ""
        let span = span(of: query, day: day, calendar: snapshot.calendar) + compared
        let currency = query.toCurrency.isEmpty ? "" : "in \(query.toCurrency)"
        
        return line(["search \(query.intent.rawValue)"] + filters(of: query, snapshot: snapshot) + order(of: query) + [span, currency, rows(card.top, snapshot: snapshot)])
    }
    
    private static func show(_ card: ShowCard, snapshot: AssistantSnapshot) -> String {
        let query = card.query
        let head = "show \(card.type.rawValue)" + (query.debtKind.map { " \($0.rawValue)" } ?? "")
        let named = { (word: String, value: MoneyValue?) -> String? in value.map { "\(word) \(RecordWords.money($0.amount, $0.code))" } }
        let parts: [String?] = [
            query.kinds.isEmpty ? nil : AssistantResults.kinds(query.kinds),
            query.mode.map { "mode \(AssistantOp.code(of: $0))" },
            query.period.map { "period \($0.rawValue)" },
            card.target.flatMap { name(of: $0, snapshot: snapshot) },
            period(from: query.from, to: query.to),
            query.days > 0 ? "days \(query.days)" : nil,
            query.date.isEmpty ? nil : "date \(query.date)",
            named("amount", query.amount),
            query.toCurrency.isEmpty ? nil : "in \(query.toCurrency)",
            query.sort?.rawValue,
            query.limit > 0 ? "limit \(query.limit)" : nil,
            named("min", query.minAmount),
            named("max", query.maxAmount)
        ]
        return line([head] + parts.compactMap(\.self))
    }
    
    private static func filters(of query: SearchQuery, snapshot: AssistantSnapshot) -> [String] {
        let exception = query.except ? "except " : ""
        let categories = query.categoryIDs.compactMap { snapshot.categoryNames[$0] }
        let payments = query.paymentIDs.compactMap { id in snapshot.payments.first { $0.id == id }?.name }
        let minimum = query.minAmount.map { "min " + RecordWords.money($0, query.currency) }
        let maximum = query.maxAmount.map { "max " + RecordWords.money($0, query.currency) }
        
        return [
            query.kinds.isEmpty ? nil : AssistantResults.kinds(query.kinds),
            names(exception + "categories", categories),
            names(exception + "payments", payments),
            query.words.isEmpty ? nil : exception + words(query.words),
            minimum,
            maximum
        ].compactMap(\.self)
    }
    
    private static func order(of query: SearchQuery) -> [String] {
        [
            query.sort?.rawValue,
            query.limit > 0 ? "limit \(query.limit)" : nil,
            query.skip > 0 ? "skip \(query.skip)" : nil,
            query.group == .none ? nil : "by \(query.group.rawValue)"
        ].compactMap(\.self)
    }
    
    private static func rows(_ top: [SearchTopRow], snapshot: AssistantSnapshot) -> String {
        let formatter = FactFormatter(locale: snapshot.locale, calendar: snapshot.calendar)
        let texts = top.map { row in
            [RecordWords.name(row.name), formatter.string(.money(row.amount)), row.day].filter { !$0.isEmpty }.joined(separator: " ")
        }
        return texts.isEmpty ? "" : "rows: " + texts.joined(separator: ", ")
    }
    
    private static func drafts(_ drafts: [DraftPayload], snapshot: AssistantSnapshot) -> String {
        let items = drafts.map { draft -> (text: String, outcome: String) in
            let created = draft.createdRef
            let isAdded = draft.done || created.flatMap { isStored($0, snapshot: snapshot) } == true
            let words = created.flatMap { RecordWords.text(of: $0, snapshot: snapshot) } ?? RecordWords.text(of: draft, snapshot: snapshot)
            return ([draft.type.rawValue, words].filter { !$0.isEmpty }.joined(separator: " "), isAdded ? "added" : "not saved")
        }
        let outcomes = Set(items.map(\.outcome))
        guard outcomes.count == 1, let outcome = outcomes.first else {
            return items.map { "\($0.text) (\($0.outcome))" }.joined(separator: ", ")
        }
        return items.map(\.text).joined(separator: ", ") + " (\(outcome))"
    }
    
    private static func change(_ card: ChangeCard, snapshot: AssistantSnapshot) -> String {
        guard let target = card.target else {
            let isApplied = card.setting.map { currentValue(of: $0, snapshot: snapshot) == card.value } ?? false
            let outcome = card.done ? "applied" : isApplied ? "already applied" : "not saved"
            let value = card.value.nonEmpty ?? card.setting.map { currentValue(of: $0, snapshot: snapshot) } ?? ""
            return line(["edit settings", "\(card.setting?.rawValue ?? "") \(AIText.clean(value, limit: Metrics.nameLimit))"], outcomes: [outcome])
        }
        
        let fields = card.lines.map { "\($0.field.rawValue) \(after(of: $0, snapshot: snapshot))" }.joined(separator: ", ")
        let head = ["edit", typeWord(of: target, snapshot: snapshot), RecordWords.text(of: target, snapshot: snapshot) ?? ""].filter { !$0.isEmpty }
        return line([head.joined(separator: " "), fields], outcomes: [card.done ? "saved" : "not saved"])
    }
    
    private static func proposed(_ proposal: DraftPayload, snapshot: AssistantSnapshot) -> String {
        let category = proposal.categoryID.flatMap { snapshot.categoryNames[$0] }.map { "category \(RecordWords.name($0))" }
        let cleared = proposal.clears.map { "\($0.rawValue) none" }
        let reminder = proposal.reminder.map { "reminder \($0.rawValue)" }
        return "edit " + ([category, reminder].compactMap(\.self) + cleared).joined(separator: ", ") + ":"
    }
    
    private static func after(of line: ChangeLine, snapshot: AssistantSnapshot) -> String {
        guard let after = line.after else { return "none" }
        guard line.field == .record(.category), case .text(let id) = after else { return plain(after) }
        return UUID(uuidString: id).flatMap { snapshot.categoryNames[$0] }.map { RecordWords.name($0) } ?? "none"
    }
    
    private static func targets(_ rows: [WriteTarget], query: SearchQuery?, snapshot: AssistantSnapshot) -> (type: String, names: String, words: String, span: String) {
        (
            type: rows.first.map { typeWord(of: $0.ref, snapshot: snapshot) } ?? query.map { journalWord(of: $0) } ?? "",
            names: listed(rows.compactMap { name(of: $0.ref, snapshot: snapshot) }),
            words: words(query?.words ?? []),
            span: query.map { span(of: $0, day: snapshot.today, calendar: snapshot.calendar) } ?? ""
        )
    }
    
    // MARK: - Outcomes
    
    private static func outcome(of row: WriteTarget, action: ActKind, snapshot: AssistantSnapshot) -> String {
        let done = switch action {
        case .pause: "paused"
        case .resume: "resumed"
        case .markPaid: "marked paid"
        case .receive: "received"
        case .skip: "skipped"
        case .unskip: "moved back"
        case .complete: "completed"
        case .reopen: "restored"
        case .repeatToday: "repeated"
        case .adjustBalance: "adjusted"
        case .change: "changed"
        }
        guard !row.done else { return done }
        
        switch action {
        case .repeatToday, .adjustBalance:
            return row.createdRef.flatMap { isStored($0, snapshot: snapshot) } == true ? done : "not done"
        case .markPaid:
            guard row.effect == nil, ActTool.isAlready(row.ref, action: action, snapshot: snapshot) else { return "not done" }
            return "already paid"
        case .change:
            return row.isAlready ? "already \(done)" : "not saved"
        default:
            guard ActTool.isAlready(row.ref, action: action, snapshot: snapshot) else { return "not done" }
            return switch action {
            case .resume: "already active"
            case .unskip: "already expected"
            case .reopen: "already open"
            default: "already \(done)"
            }
        }
    }
    
    private static func deletionOutcome(of row: WriteTarget, snapshot: AssistantSnapshot) -> String {
        guard !row.done else { return "deleted" }
        
        return isStored(row.ref, snapshot: snapshot) == false ? "already deleted" : "not done"
    }
    
    private static func isStored(_ ref: TargetRef, snapshot: AssistantSnapshot) -> Bool? {
        switch ref {
        case .payment(let id): snapshot.payments.contains { $0.id == id }
        case .plan(let id): snapshot.plans.contains { $0.id == id }
        case .goal(let id): snapshot.goals.contains { $0.id == id }
        case .goalMove(let id): snapshot.moves.contains { $0.id == id }
        case .debt(let id): snapshot.debts.contains { $0.id == id }
        case .repayment(let id): snapshot.debtPayments.values.contains { $0.contains { $0.id == id } }
        case .asset(let id): snapshot.assets.contains { $0.id == id }
        case .ledgerEntry(let id): snapshot.entries.values.contains { $0.contains { $0.id == id } }
        case .balanceRecord(let id): snapshot.balanceRecords.contains { $0.id == id }
        case .spend, .income, .charge, .expected, .category: nil
        }
    }
    
    private static func currentValue(of setting: SettingKey, snapshot: AssistantSnapshot) -> String {
        let settings = snapshot.settings
        let switchCode: (Bool) -> String = { $0 ? "on" : "off" }
        return switch setting {
        case .name: snapshot.name ?? ""
        case .theme: settings.theme.rawValue
        case .accent: settings.accent.rawValue
        case .appIcon: settings.appIcon.rawValue
        case .backgroundAnimation: switchCode(settings.isBackgroundAnimated)
        case .backgroundIntensity: String(Int((settings.backgroundIntensity * 100).rounded()))
        case .haptics: switchCode(settings.isHapticsOn)
        case .balance: switchCode(snapshot.isBalanceOn)
        case .language: settings.languageID
        case .mainCurrency: snapshot.currency.baseCode
        case .entryCurrency: settings.entryCode
        }
    }
    
    // MARK: - Names
    
    private static func name(of ref: TargetRef, snapshot: AssistantSnapshot) -> String? {
        switch ref {
        case .payment(let id): snapshot.payments.first { $0.id == id }.flatMap { RecordWords.name($0.name).nonEmpty }
        case .plan(let id): snapshot.plans.first { $0.id == id }.flatMap { RecordWords.name($0.name).nonEmpty }
        case .goal(let id): snapshot.goals.first { $0.id == id }.flatMap { RecordWords.name($0.name).nonEmpty }
        case .debt(let id): snapshot.debts.first { $0.id == id }.flatMap { RecordWords.name($0.name).nonEmpty }
        case .asset(let id): snapshot.assets.first { $0.id == id }.flatMap { RecordWords.name($0.name).nonEmpty }
        case .spend, .income, .charge, .expected, .goalMove, .repayment, .ledgerEntry, .balanceRecord, .category: RecordWords.text(of: ref, snapshot: snapshot)
        }
    }
    
    private static func typeWord(of ref: TargetRef, snapshot: AssistantSnapshot) -> String {
        let type: TargetType = switch ref {
        case .spend: .spend
        case .income: .income
        case .payment(let id), .charge(let id, _): snapshot.payments.first { $0.id == id }?.kind == .expense ? .bill : .subscription
        case .plan, .expected: .regularIncome
        case .goal: .goal
        case .goalMove: .goalMove
        case .debt: .debt
        case .repayment: .repayment
        case .asset: .asset
        case .ledgerEntry: .ledgerEntry
        case .balanceRecord: .balance
        case .category: .category
        }
        return type.rawValue
    }
    
    private static func journalWord(of query: SearchQuery) -> String {
        (query.kinds == [.income] ? TargetType.income : .spend).rawValue
    }
    
    private static func words(_ words: [String]) -> String {
        words.isEmpty ? "" : "words " + words.joined(separator: ", ")
    }
    
    private static func names(_ label: String, _ names: [String]) -> String {
        let shown = listed(names.map { RecordWords.name($0) }.filter { !$0.isEmpty })
        return shown.isEmpty ? "" : "\(label) \(shown)"
    }
    
    private static func listed(_ names: [String]) -> String {
        names.prefix(nameLimit).joined(separator: ", ") + (names.count > nameLimit ? " +\(names.count - nameLimit)" : "")
    }
    
    // MARK: - Text
    
    private static func span(of query: SearchQuery, day: Date, calendar: Calendar) -> String {
        guard let preset = query.preset else { return period(from: query.from, to: query.to) }
        guard preset != .allTime else { return "all time" }
        
        let window = SearchEngine(calendar: calendar, today: day).window(of: SearchQuery(preset: preset))
        let last = calendar.date(byAdding: .day, value: -1, to: window.end) ?? window.start
        return period(from: calendar.dayString(from: window.start), to: calendar.dayString(from: last))
    }
    
    private static func plain(_ value: FactValue) -> String {
        switch value {
        case .money(let money): RecordWords.money(money.amount, money.code)
        case .count(let count): "\(count)"
        case .percent(let percent): "\(percent)%"
        case .ratio(let ratio): "\(ratio)"
        case .day(let day): day
        case .period(let from, let to): period(from: from, to: to)
        case .month(let month): month
        case .text(let text): RecordWords.name(text)
        }
    }
    
    private static func period(from: String, to: String) -> String {
        switch (from.isEmpty, to.isEmpty) {
        case (true, true): ""
        case _ where from == to: from
        default: "\(from)..\(to)"
        }
    }
    
    private static func line(_ parts: [String], outcomes: [String] = []) -> String {
        let text = parts.filter { !$0.isEmpty }.joined(separator: "; ")
        var counts: [(outcome: String, count: Int)] = []
        for outcome in outcomes {
            if let index = counts.firstIndex(where: { $0.outcome == outcome }) {
                counts[index].count += 1
            } else {
                counts.append((outcome, 1))
            }
        }
        
        guard !counts.isEmpty else { return text }
        let summary = counts.count == 1 ? counts[0].outcome : counts.map { "\($0.outcome) ×\($0.count)" }.joined(separator: ", ")
        return "\(text) (\(summary))"
    }
    
    private static func head(of text: String, limit: Int) -> String {
        guard text.utf16.count > limit else { return text }
        
        let head = text.prefix(count(of: text, within: limit))
        if let range = head.range(of: "; ", options: .backwards) {
            return String(head[..<range.lowerBound])
        }
        return String(head[..<(head.lastIndex(of: " ") ?? head.endIndex)])
    }
    
    private static func tail(of text: String, limit: Int) -> String {
        guard text.utf16.count > limit else { return text }
        
        let tail = text.suffix(count(of: text.reversed(), within: limit))
        return String(tail[(tail.firstIndex(of: " ").map { tail.index(after: $0) } ?? tail.startIndex)...])
    }
    
    private static func count(of characters: some Sequence<Character>, within limit: Int) -> Int {
        var size = 0
        return characters.prefix { character in
            size += character.utf16.count
            return size <= limit
        }
        .count
    }
}
