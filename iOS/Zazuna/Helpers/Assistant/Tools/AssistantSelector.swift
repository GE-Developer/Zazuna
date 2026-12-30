//
//  AssistantSelector.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AssistantSelector {
    struct Filter {
        let from: Date?
        let to: Date?
        let amount: Decimal?
        let min: Decimal?
        let max: Decimal?
        let code: String
        let matcher: RecordMatcher
        let currency: CurrencySnapshot
        
        var hasDays: Bool {
            from != nil || to != nil
        }
        
        var onlyDay: Date? {
            from == to ? from : nil
        }
        
        init(_ op: AssistantOp, snapshot: AssistantSnapshot) {
            let parser = AIValueParser(calendar: snapshot.calendar)
            let from = parser.day(from: op.from)
            let to = parser.day(from: op.to)
            let date = from == nil && to == nil ? parser.day(from: op.date) : nil
            self.from = from ?? date
            self.to = to ?? date
            amount = parser.amount(from: op.amount)
            min = parser.amount(from: op.minAmount)
            max = parser.amount(from: op.maxAmount)
            code = op.currency.uppercased()
            matcher = RecordMatcher(words: op.words)
            currency = snapshot.currency
        }
        
        func contains(_ day: Date) -> Bool {
            (from.map { day >= $0 } ?? true) && (to.map { day <= $0 } ?? true)
        }
        
        func isNamed(_ own: Decimal, in itemCode: String) -> Bool {
            amount.map { $0 == own && (code.isEmpty || code == itemCode) } ?? true
        }
        
        func isWithinLimits(_ own: Decimal?, in itemCode: String) -> Bool {
            guard min != nil || max != nil else { return true }
            guard let value = own.flatMap({ currency.convert($0, from: itemCode, to: code.nonEmpty ?? currency.baseCode) }) else { return false }
            return (min.map { value >= $0 } ?? true) && (max.map { value <= $0 } ?? true)
        }
        
        func isWritten(in texts: [String]) -> Bool {
            matcher.isEmpty || matcher.matches(texts)
        }
    }
    
    static let bulkEditLimit = 200
    
    private static let limit = 20
    
    static func resolve(_ op: AssistantOp, type: TargetType, maps: ContextMaps, snapshot: AssistantSnapshot) -> SelectorResolution {
        var found = candidates(of: op, type: type, maps: maps, snapshot: snapshot)
        if targetsDays(of: op, type: type) {
            let added = addedInChat(found, on: op, snapshot: snapshot)
            found = added.isEmpty ? days(of: found, op: op, snapshot: snapshot) : added
        }
        let bulkEdit = EditTool.bulkProposal(for: op, type: type, maps: maps, snapshot: snapshot)
        if let bulkEdit {
            let settled = EditTool.settled(by: bulkEdit, snapshot: snapshot)
            let open = found.filter { !settled.contains($0) }
            found = open.isEmpty ? found : open
        }
        if let action = op.action, op.ref == 0, op.refs.isEmpty, op.pick != .none || op.all {
            let open = found.filter { !ActTool.isAlready($0, action: action, snapshot: snapshot) }
            found = open.isEmpty ? found : open
        }
        if op.pick != .none {
            found = PickSorter.first(op.pick, of: found, type: type, snapshot: snapshot).map { [$0] } ?? []
        }
        if op.kind == .act {
            found = targets(of: found, action: op.action, date: op.date, snapshot: snapshot)
        }
        
        switch found.count {
        case 0: return .none
        case 1: return .one(found[0])
        default: return .many(Array(found.prefix(bulkEdit == nil ? limit : bulkEditLimit)), total: found.count)
        }
    }
    
    static func targetsDays(of op: AssistantOp, type: TargetType) -> Bool {
        let picksInOne = op.pick != .none && Set(indexes(of: op)).count == 1
        return (namesDay(op) || picksInOne) && [.edit, .delete].contains(op.kind) && [.subscription, .bill, .regularIncome].contains(type)
    }
    
    static func query(of op: AssistantOp, type: TargetType, maps: ContextMaps, calendar: Calendar) -> SearchQuery? {
        guard type == .spend || type == .income else { return nil }
        
        let parser = AIValueParser(calendar: calendar)
        let isDated = !op.from.isEmpty || !op.to.isEmpty
        let from = isDated ? op.from : op.date
        let to = isDated ? op.to : op.date
        return SearchQuery(
            intent: .find,
            kinds: [type == .income ? .income : .spending],
            categoryIDs: op.categories.compactMap { maps.categories[$0] },
            words: op.words,
            from: from,
            to: to,
            minAmount: parser.amount(from: op.minAmount),
            maxAmount: parser.amount(from: op.maxAmount),
            currency: op.minAmount.isEmpty && op.maxAmount.isEmpty ? "" : op.currency.uppercased(),
            preset: from.isEmpty && to.isEmpty ? .allTime : nil
        )
    }
    
    static func itemID(of ref: TargetRef) -> UUID? {
        switch ref {
        case .spend(let id), .income(let id), .payment(let id), .plan(let id), .goal(let id), .goalMove(let id),
             .debt(let id), .repayment(let id), .asset(let id), .ledgerEntry(let id), .balanceRecord(let id), .category(let id):
            id
        case .charge, .expected:
            nil
        }
    }
    
    static func planDay(of receipt: Spend, calendar: Calendar) -> String {
        receipt.planDay ?? calendar.dayString(from: receipt.day)
    }
    
    // MARK: - Candidates
    
    private static func candidates(of op: AssistantOp, type: TargetType, maps: ContextMaps, snapshot: AssistantSnapshot) -> [TargetRef] {
        switch type {
        case .spend:
            return journal(snapshot.spends, op: op, maps: maps, snapshot: snapshot).map { .spend($0.id) }
        case .income:
            return journal(snapshot.incomes.filter { $0.planID == nil }, op: op, maps: maps, snapshot: snapshot).map { .income($0.id) }
        case .subscription, .bill:
            let kind: PaymentKind = type == .subscription ? .subscription : .expense
            let shown = PickSorter.sections(of: snapshot.payments.filter { $0.kind == kind }, snapshot: snapshot).flatMap { $0 }
            return named(shown, op: op, map: maps.payments, categories: categories(of: op, in: maps), snapshot: snapshot) { ($0.id, [$0.name, $0.purpose], $0.categoryID, $0.amount, $0.currencyCode) }
                .map { .payment($0.id) }
        case .regularIncome:
            let shown = snapshot.plans.filter { !$0.isArchived } + snapshot.plans.filter(\.isArchived)
            return named(shown, op: op, map: maps.plans, categories: categories(of: op, in: maps), snapshot: snapshot) { ($0.id, [$0.name], $0.categoryID, $0.amount, $0.currencyCode) }
                .map { .plan($0.id) }
        case .goal:
            return named(snapshot.screenGoals, op: op, map: maps.goals, snapshot: snapshot) { ($0.id, [$0.name], nil, $0.target, $0.currencyCode) }
                .map { .goal($0.id) }
        case .debt:
            let calculator = DebtCalculator(calendar: snapshot.calendar)
            return named(sided(snapshot.screenDebts, by: op), op: op, map: maps.debts, snapshot: snapshot) { debt in
                (debt.id, [debt.name], nil, calculator.left(of: debt, repaid: calculator.repaid(by: snapshot.debtPayments[debt.id] ?? [])), debt.currencyCode)
            }
            .map { .debt($0.id) }
        case .asset:
            let shown = AssetCalculator().sorted(snapshot.assets, convert: snapshot.currency.conversion)
            return named(shown, op: op, map: maps.assets, snapshot: snapshot) { ($0.id, [$0.name], nil, $0.amount, $0.currencyCode) }
                .map { .asset($0.id) }
        case .category:
            return named(snapshot.categories, op: op, map: maps.categories, snapshot: snapshot) { ($0.id, title(of: $0.id, snapshot: snapshot), nil, nil, "") }
                .map { .category($0.id) }
        case .goalMove:
            let goals = parents(of: op, in: maps.goals)
            let kind = op.direction.flatMap { GoalMoveKind(rawValue: $0.rawValue) }
            let moves = snapshot.moves.filter { move in (goals.map { $0.contains(move.goalID) } ?? true) && (kind.map { move.kind == $0 } ?? true) }
            let names = names(of: snapshot.goals, id: \.id, name: \.name)
            return childRecords(moves, op: op, snapshot: snapshot) { ($0.day, $0.createdAt, $0.amount, $0.currencyCode, [$0.note, names[$0.goalID] ?? ""]) }
                .map { .goalMove($0.id) }
        case .repayment:
            let debts = parents(of: op, in: maps.debts)
            let repayments = sided(snapshot.debts, by: op)
                .filter { debt in debts.map { $0.contains(debt.id) } ?? true }
                .flatMap { snapshot.debtPayments[$0.id] ?? [] }
            let names = names(of: snapshot.debts, id: \.id, name: \.name)
            return childRecords(repayments, op: op, snapshot: snapshot) { ($0.day, $0.createdAt, $0.amount, $0.currencyCode, [$0.note, names[$0.debtID] ?? ""]) }
                .map { .repayment($0.id) }
        case .ledgerEntry:
            let assets = parents(of: op, in: maps.assets)
            let kind = op.direction.flatMap { AssetEntryKind(rawValue: $0.rawValue) }
            let entries = snapshot.assets
                .filter { asset in assets.map { $0.contains(asset.id) } ?? true }
                .flatMap { snapshot.entries[$0.id] ?? [] }
                .filter { entry in kind.map { entry.kind == $0 } ?? true }
            let names = names(of: snapshot.assets, id: \.id, name: \.name)
            return childRecords(entries, op: op, snapshot: snapshot) { ($0.day, $0.createdAt, $0.amount, $0.currencyCode, [$0.note, names[$0.assetID] ?? ""]) }
                .map { .ledgerEntry($0.id) }
        case .balance:
            let records = snapshot.balanceRecords.sorted { BalanceRecord.isOrdered($1, $0) }
            let filter = Filter(op, snapshot: snapshot)
            guard filter.hasDays || op.pick != .none || op.all else { return records.prefix(1).map { .balanceRecord($0.id) } }
            return records.filter { filter.contains($0.day) }.map { .balanceRecord($0.id) }
        case .imports, .settings:
            return []
        }
    }
    
    private static func journal(_ spends: [Spend], op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> [Spend] {
        let filter = Filter(op, snapshot: snapshot)
        let categories = categories(of: op, in: maps)
        let calculator = SpendCalculator()
        let baseCode = snapshot.currency.baseCode
        let convert = snapshot.currency.conversion
        
        return spends
            .filter { spend in
                let isInLimitCurrency = spend.currencyCode == filter.code
                let value = isInLimitCurrency ? spend.amount : calculator.baseAmount(of: spend, baseCode: baseCode, convert: convert)
                return (categories.isEmpty || spend.categoryID.map { categories.contains($0) } == true)
                    && filter.contains(spend.day)
                    && filter.isNamed(spend.amount, in: spend.currencyCode)
                    && filter.isWithinLimits(value, in: isInLimitCurrency ? spend.currencyCode : baseCode)
                    && filter.isWritten(in: [spend.note] + title(of: spend.categoryID, snapshot: snapshot))
            }
            .sorted { ($0.day, $0.createdAt) > ($1.day, $1.createdAt) }
    }
    
    private static func childRecords<Item>(
        _ items: [Item],
        op: AssistantOp,
        snapshot: AssistantSnapshot,
        facts: (Item) -> (day: Date, createdAt: Date, amount: Decimal, code: String, texts: [String])
    ) -> [Item] {
        let filter = Filter(op, snapshot: snapshot)
        return items
            .filter { item in
                let fact = facts(item)
                return filter.contains(fact.day)
                    && filter.isNamed(fact.amount, in: fact.code)
                    && filter.isWithinLimits(fact.amount, in: fact.code)
                    && filter.isWritten(in: fact.texts)
            }
            .sorted { (facts($0).day, facts($0).createdAt) > (facts($1).day, facts($1).createdAt) }
    }
    
    private static func named<Item>(
        _ items: [Item],
        op: AssistantOp,
        map: [Int: UUID],
        categories: Set<UUID> = [],
        snapshot: AssistantSnapshot,
        facts: (Item) -> (id: UUID, texts: [String], categoryID: UUID?, amount: Decimal?, code: String)
    ) -> [Item] {
        if let ids = parents(of: op, in: map) {
            return items.filter { ids.contains(facts($0).id) }
        }
        
        let filter = Filter(op, snapshot: snapshot)
        return items.filter { item in
            let fact = facts(item)
            return (categories.isEmpty || fact.categoryID.map { categories.contains($0) } == true)
                && filter.isWithinLimits(fact.amount, in: fact.code)
                && filter.isWritten(in: fact.texts + title(of: fact.categoryID, snapshot: snapshot))
        }
    }
    
    private static func categories(of op: AssistantOp, in maps: ContextMaps) -> Set<UUID> {
        Set(op.categories.compactMap { maps.categories[$0] })
    }
    
    private static func title(of categoryID: UUID?, snapshot: AssistantSnapshot) -> [String] {
        [categoryID.flatMap { snapshot.categoryNames[$0] }].compactMap(\.self)
    }
    
    private static func names<Item>(of items: [Item], id: (Item) -> UUID, name: (Item) -> String) -> [UUID: String] {
        Dictionary(items.map { (id($0), name($0)) }) { first, _ in first }
    }
    
    private static func sided(_ debts: [Debt], by op: AssistantOp) -> [Debt] {
        guard let kind = op.direction?.debtKind, indexes(of: op).isEmpty else { return debts }
        return debts.filter { $0.kind == kind }
    }
    
    private static func parents(of op: AssistantOp, in map: [Int: UUID]) -> Set<UUID>? {
        let named = indexes(of: op)
        return named.isEmpty ? nil : Set(named.compactMap { map[$0] })
    }
    
    private static func indexes(of op: AssistantOp) -> [Int] {
        ([op.ref] + op.refs).filter { $0 > 0 }
    }
    
    // MARK: - Days
    
    private static func namesDay(_ op: AssistantOp) -> Bool {
        !op.date.isEmpty || !op.from.isEmpty || !op.to.isEmpty
    }
    
    private static func addedInChat(_ refs: [TargetRef], on op: AssistantOp, snapshot: AssistantSnapshot) -> [TargetRef] {
        guard op.kind == .delete, let day = Filter(op, snapshot: snapshot).onlyDay else { return [] }
        
        let added = Set(snapshot.chatDrafts.map(\.id))
        return refs.filter { ref in
            let first: Date? = switch ref {
            case .payment(let id) where added.contains(id): snapshot.payments.first { $0.id == id }?.firstBillDate
            case .plan(let id) where added.contains(id): snapshot.plans.first { $0.id == id }?.firstDate
            default: nil
            }
            return first.map { snapshot.calendar.isDate($0, inSameDayAs: day) } ?? false
        }
    }
    
    private static func days(of refs: [TargetRef], op: AssistantOp, snapshot: AssistantSnapshot) -> [TargetRef] {
        let filter = Filter(op, snapshot: snapshot)
        guard filter.hasDays || !namesDay(op) else { return [] }
        
        return refs.flatMap { ref -> [TargetRef] in
            switch ref {
            case .payment(let id): paidCharges(of: id, filter: filter, snapshot: snapshot)
            case .plan(let id): receipts(of: id, filter: filter, snapshot: snapshot)
            default: []
            }
        }
    }
    
    private static func paidCharges(of id: UUID, filter: Filter, snapshot: AssistantSnapshot) -> [TargetRef] {
        guard let payment = snapshot.payments.first(where: { $0.id == id }) else { return [] }
        
        let calendar = snapshot.calendar
        return payment.paidAmounts.keys.sorted { $0 > $1 }.compactMap { day -> TargetRef? in
            guard let date = calendar.date(fromDay: day), filter.contains(date), isDue(payment, on: date, snapshot: snapshot) else { return nil }
            return .charge(payment: id, day: day)
        }
    }
    
    private static func receipts(of id: UUID, filter: Filter, snapshot: AssistantSnapshot) -> [TargetRef] {
        let calendar = snapshot.calendar
        let day: (Spend) -> String = { planDay(of: $0, calendar: calendar) }
        return snapshot.incomes
            .filter { income in income.planID == id && calendar.date(fromDay: day(income)).map { filter.contains($0) } == true }
            .sorted { (day($0), $0.createdAt) > (day($1), $1.createdAt) }
            .map { .income($0.id) }
    }
    
    private static func isDue(_ payment: Payment, on day: Date, snapshot: AssistantSnapshot) -> Bool {
        let calendar = snapshot.calendar
        let next = calendar.date(byAdding: .day, value: 1, to: day) ?? day
        return day <= calendar.startOfDay(for: snapshot.today) && !RecurrenceCalculator(calendar: calendar).dueDates(for: payment, from: day, until: next).isEmpty
    }
    
    // MARK: - Act Targets
    
    private static func targets(of refs: [TargetRef], action: ActKind?, date: String, snapshot: AssistantSnapshot) -> [TargetRef] {
        switch action {
        case .markPaid?: refs.compactMap { charge(of: $0, date: date, snapshot: snapshot) }
        case .receive?, .skip?: refs.compactMap { expectation(of: $0, date: date, snapshot: snapshot) }
        case .unskip?: refs.compactMap { skippedDay(of: $0, date: date, snapshot: snapshot) }
        default: refs
        }
    }
    
    private static func charge(of ref: TargetRef, date: String, snapshot: AssistantSnapshot) -> TargetRef? {
        guard case .payment(let id) = ref, let payment = snapshot.payments.first(where: { $0.id == id }) else { return nil }
        
        let calendar = snapshot.calendar
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: snapshot.today)) ?? snapshot.today
        let day = if let named = AIValueParser(calendar: calendar).day(from: date) {
            IncomeScheduleCalculator(calendar: calendar).day(nearestTo: named, of: payment, until: tomorrow)
        } else {
            RecurrenceCalculator(calendar: calendar).latestDueDate(for: payment, today: snapshot.today)
        }
        return day.map { .charge(payment: id, day: calendar.dayString(from: $0)) }
    }
    
    private static func expectation(of ref: TargetRef, date: String, snapshot: AssistantSnapshot) -> TargetRef? {
        guard case .plan(let id) = ref, let plan = snapshot.plans.first(where: { $0.id == id }) else { return nil }
        
        let calendar = snapshot.calendar
        if let named = AIValueParser(calendar: calendar).day(from: date) {
            return plannedDay(nearestTo: named, of: plan, snapshot: snapshot)
        }
        
        let schedule = IncomeScheduleCalculator(calendar: calendar)
        if let first = schedule.expected(of: [plan], received: snapshot.incomes, today: snapshot.today).first {
            return .expected(plan: id, day: calendar.dayString(from: first.date))
        }
        
        let latest = RecurrenceCalculator(calendar: calendar).latestDueDate(for: plan, today: snapshot.today)
            .map { TargetRef.expected(plan: id, day: calendar.dayString(from: $0)) }
        return latest.flatMap { ActTool.isAlready($0, action: .receive, snapshot: snapshot) ? $0 : nil }
    }
    
    private static func skippedDay(of ref: TargetRef, date: String, snapshot: AssistantSnapshot) -> TargetRef? {
        guard case .plan(let id) = ref, let plan = snapshot.plans.first(where: { $0.id == id }) else { return nil }
        
        guard let named = AIValueParser(calendar: snapshot.calendar).day(from: date) else {
            return plan.skippedDays.max().map { .expected(plan: id, day: $0) }
        }
        
        return plannedDay(nearestTo: named, of: plan, snapshot: snapshot)
    }
    
    private static func plannedDay(nearestTo date: Date, of plan: IncomePlan, snapshot: AssistantSnapshot) -> TargetRef? {
        IncomeScheduleCalculator(calendar: snapshot.calendar)
            .day(nearestTo: date, of: plan, received: snapshot.incomes)
            .map { .expected(plan: plan.id, day: snapshot.calendar.dayString(from: $0)) }
    }
}
