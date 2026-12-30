//
//  DraftFiller.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct DraftFiller: Sendable {
    static let wholeAmount = "all"
    
    private var calendar: Calendar {
        snapshot.calendar
    }
    
    private var start: Date {
        calendar.startOfDay(for: snapshot.today)
    }
    
    private var parser: AIValueParser {
        AIValueParser(calendar: calendar)
    }
    
    private var activeGoals: [Goal] {
        snapshot.goals.filter { !$0.isCompleted }
    }
    
    let snapshot: AssistantSnapshot
    let maps: ContextMaps
    
    private let oldAfterDays = 60
    
    func items(from records: [DraftFields]) -> (items: [DraftItem], dropped: [DraftFields]) {
        records.reduce(into: (items: [], dropped: [])) { result, fields in
            if let item = item(from: fields) {
                result.items.append(item)
            } else {
                result.dropped.append(fields)
            }
        }
    }
    
    func item(from fields: DraftFields) -> DraftItem? {
        var marks = self.marks(of: fields)
        let title = name(fields.title)
        let category = categoryID(of: fields, marks: &marks)
        let spoken = parser.day(from: fields.date)
        
        switch fields.type {
        case .spend, .income:
            let currency = code(fields.currency, fallback: snapshot.entryCode, marks: &marks)
            let spend = Spend(
                kind: fields.type == .income ? .income : .spending,
                amount: requiredAmount(fields.amount, code: currency, marks: &marks) ?? 0,
                currencyCode: currency,
                day: oneOffDay(spoken, marks: &marks),
                categoryID: category,
                note: title,
                createdAt: snapshot.today
            )
            return DraftItem(type: fields.type, record: .spend(spend), marks: marks)
        case .subscription, .bill:
            let currency = code(fields.currency, fallback: snapshot.entryCode, marks: &marks)
            let first = spoken ?? start
            let payment = Payment(
                kind: fields.type == .subscription ? .subscription : .expense,
                name: title,
                purpose: note(fields.note),
                amount: requiredAmount(fields.amount, code: currency, marks: &marks),
                currencyCode: currency,
                cycle: cycle(fields.cycle, marks: &marks),
                firstBillDate: first,
                lastBillDate: lastDay(fields.endDate, after: first, marks: &marks),
                categoryID: category,
                reminder: reminder(fields.reminder),
                createdAt: snapshot.today
            )
            return DraftItem(type: fields.type, record: .payment(payment), marks: named(title, marks))
        case .regularIncome:
            let currency = code(fields.currency, fallback: snapshot.entryCode, marks: &marks)
            if let spoken, spoken < start {
                marks.insert(.date)
            }
            let plan = IncomePlan(
                name: title,
                amount: requiredAmount(fields.amount, code: currency, marks: &marks),
                currencyCode: currency,
                cycle: cycle(fields.cycle, marks: &marks),
                firstDate: spoken ?? start,
                categoryID: category,
                note: note(fields.note),
                createdAt: snapshot.today
            )
            return DraftItem(type: .regularIncome, record: .incomePlan(plan), marks: named(title, marks))
        case .newGoal:
            return newGoal(from: fields, title: title, marks: marks)
        case .goalDeposit, .goalWithdrawal:
            return move(from: fields, title: title, marks: marks)
        case .debt:
            return debt(from: fields, title: title, marks: marks)
        case .repayment:
            return repayment(from: fields, marks: marks)
        case .asset:
            let currency = code(fields.currency, fallback: snapshot.entryCode, marks: &marks)
            let asset = Asset(
                name: title,
                amount: optionalAmount(fields.amount, code: currency, marks: &marks),
                currencyCode: currency,
                category: AssetCategory(rawValue: fields.code) ?? unknownCode(.other, marks: &marks),
                note: note(fields.note),
                createdAt: snapshot.today
            )
            return DraftItem(type: .asset, record: .asset(asset), marks: named(title, marks))
        case .ledgerEntry:
            return ledgerEntry(from: fields, marks: marks)
        case .category:
            guard !title.isEmpty, let kind = KindCode(rawValue: fields.code)?.kind else { return nil }
            return DraftItem(type: .category, record: .category(name: title, kind: kind), marks: marks)
        case .balance:
            return nil
        }
    }
    
    func marks(of fields: DraftFields) -> Set<AIField> {
        Set(fields.unsure.compactMap { AIField($0, in: fields.type) })
    }
    
    func optionalAmount(_ text: String, code: String, marks: inout Set<AIField>) -> Decimal? {
        guard let value = parser.amount(from: text) else { return nil }
        let result = value.rounded(fractionDigits: CurrencyDigits.fractionDigits(of: code))
        guard result > 0 else {
            marks.insert(.amount)
            return nil
        }
        if result != value {
            marks.insert(.amount)
        }
        return result
    }
    
    func code(_ value: String, fallback: String, marks: inout Set<AIField>) -> String {
        let upper = value.uppercased()
        if snapshot.knownCodes.contains(upper) {
            return upper
        }
        if !value.isEmpty {
            marks.insert(.currency)
        }
        return fallback
    }
    
    func reminder(_ code: String) -> ReminderOffset {
        switch code {
        case "same_day": .sameDay
        case "one_day": .oneDay
        case "three_days": .threeDays
        case "one_week": .oneWeek
        default: .none
        }
    }
    
    func name(_ text: String) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Metrics.nameLimit))
    }
    
    func note(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    // MARK: - Goals
    
    private func move(from fields: DraftFields, title: String, marks: Set<AIField>) -> DraftItem? {
        var marks = marks
        if let goal = maps.goals[fields.goal].flatMap({ id in snapshot.goals.first { $0.id == id } }) {
            return move(from: fields, to: goal, marks: marks)
        }
        if activeGoals.count == 1, let goal = activeGoals.first {
            if !title.isEmpty, !DraftDecorator.isSame(title, goal.name) {
                marks.insert(.goal)
            }
            return move(from: fields, to: goal, marks: marks)
        }
        if activeGoals.isEmpty {
            return newGoal(insteadOf: fields, title: title)
        }
        
        let waiting = goalMove(from: fields, goalID: UUID(), fallback: "", marks: &marks)
        marks.remove(.goal)
        return DraftItem(type: fields.type, record: .goalMove(waiting), marks: marks, needsGoal: true)
    }
    
    private func move(from fields: DraftFields, to goal: Goal, marks: Set<AIField>) -> DraftItem {
        var marks = marks
        let move = goalMove(from: fields, goalID: goal.id, fallback: goal.currencyCode, marks: &marks)
        return DraftItem(type: fields.type == .goalWithdrawal ? .goalWithdrawal : .goalDeposit, record: .goalMove(move), marks: marks)
    }
    
    private func goalMove(from fields: DraftFields, goalID: UUID, fallback: String, marks: inout Set<AIField>) -> GoalMove {
        let currency = code(fields.currency, fallback: fallback, marks: &marks)
        return GoalMove(
            goalID: goalID,
            kind: fields.type == .goalWithdrawal ? .withdrawal : .deposit,
            amount: requiredAmount(fields.amount, code: currency, marks: &marks) ?? 0,
            currencyCode: currency,
            day: oneOffDay(parser.day(from: fields.date), marks: &marks),
            note: note(fields.note),
            createdAt: snapshot.today
        )
    }
    
    private func newGoal(insteadOf fields: DraftFields, title: String) -> DraftItem? {
        guard fields.type == .goalDeposit, parser.amount(from: fields.amount) != nil else { return nil }
        var marks = self.marks(of: fields).subtracting([.goal, .amount])
        let currency = code(fields.currency, fallback: snapshot.entryCode, marks: &marks)
        let saved = requiredAmount(fields.amount, code: currency, marks: &marks)
        return newGoal(from: fields, title: title, marks: marks, saved: saved, currency: currency)
    }
    
    private func newGoal(from fields: DraftFields, title: String, marks: Set<AIField>, saved: Decimal? = nil, currency: String? = nil) -> DraftItem {
        var marks = marks
        let code = currency ?? code(fields.currency, fallback: snapshot.entryCode, marks: &marks)
        let spoken = parser.day(from: fields.deadline)
        let deadline = spoken.flatMap { $0 > start ? $0 : nil }
        if spoken != nil, deadline == nil {
            marks.insert(.date)
        }
        var ignored: Set<AIField> = []
        let target = fields.type == .newGoal ? optionalAmount(fields.amount, code: code, marks: &marks) : nil
        let kept = saved ?? (fields.type == .newGoal ? optionalAmount(fields.saved, code: code, marks: &ignored) : nil)
        let goal = Goal(name: title, currencyCode: code, target: target, deadline: deadline, note: note(fields.note), createdAt: snapshot.today)
        return DraftItem(type: .newGoal, record: .goal(goal, saved: kept), marks: named(title, marks))
    }
    
    // MARK: - Debts and Assets
    
    private func debt(from fields: DraftFields, title: String, marks: Set<AIField>) -> DraftItem {
        var marks = marks
        let spoken = DebtKind(rawValue: fields.direction)
        if spoken == nil {
            marks.insert(.debtKind)
        }
        let kind = spoken ?? .borrowed
        let currency = code(fields.currency, fallback: snapshot.entryCode, marks: &marks)
        var ignored: Set<AIField> = []
        let debt = Debt(
            name: title,
            kind: kind,
            category: DebtCategory.choices(for: kind).first { $0.rawValue == fields.code } ?? unknownCode(.other, marks: &marks),
            amount: requiredAmount(fields.amount, code: currency, marks: &marks) ?? 0,
            currencyCode: currency,
            dueDate: parser.day(from: fields.dueDate),
            note: note(fields.note),
            createdAt: snapshot.today
        )
        let repaid = optionalAmount(fields.saved, code: currency, marks: &ignored)
        return DraftItem(type: .debt, record: .debt(debt, saved: repaid), marks: named(title, marks))
    }
    
    private func repayment(from fields: DraftFields, marks: Set<AIField>) -> DraftItem? {
        let chosen = maps.debts[fields.debt].flatMap { id in snapshot.debts.first { $0.id == id } }
        let open = snapshot.openDebts(of: DebtKind(rawValue: fields.direction))
        guard let debt = chosen ?? (open.count == 1 ? open.first : nil) else { return nil }
        
        var marks = marks
        if chosen == nil {
            marks.insert(.debt)
        }
        let currency = code(fields.currency, fallback: debt.currencyCode, marks: &marks)
        if currency != debt.currencyCode {
            marks.insert(.currency)
        }
        let payment = DebtPayment(
            debtID: debt.id,
            amount: repaymentAmount(fields.amount, in: currency, of: debt, marks: &marks) ?? 0,
            currencyCode: debt.currencyCode,
            day: oneOffDay(parser.day(from: fields.date), marks: &marks),
            note: note(fields.note),
            createdAt: snapshot.today
        )
        return DraftItem(type: .repayment, record: .repayment(payment), marks: marks)
    }
    
    private func repaymentAmount(_ text: String, in code: String, of debt: Debt, marks: inout Set<AIField>) -> Decimal? {
        guard text == Self.wholeAmount else {
            guard code != debt.currencyCode else { return requiredAmount(text, code: code, marks: &marks) }
            return convertedAmount(text, from: code, to: debt.currencyCode, marks: &marks)
        }
        
        let calculator = DebtCalculator(calendar: calendar)
        let left = calculator.left(of: debt, repaid: calculator.repaid(by: snapshot.debtPayments[debt.id] ?? []))
        guard left > 0 else {
            marks.insert(.amount)
            return nil
        }
        return left
    }
    
    private func convertedAmount(_ text: String, from code: String, to debtCode: String, marks: inout Set<AIField>) -> Decimal? {
        marks.insert(.amount)
        let amount = parser.amount(from: text)
            .flatMap { snapshot.currency.convert($0, from: code, to: debtCode) }?
            .rounded(fractionDigits: CurrencyDigits.fractionDigits(of: debtCode))
        return amount.flatMap { $0 > 0 ? $0 : nil }
    }
    
    private func ledgerEntry(from fields: DraftFields, marks: Set<AIField>) -> DraftItem? {
        let chosen = maps.assets[fields.asset].flatMap { id in snapshot.assets.first { $0.id == id } }
        guard let asset = chosen ?? (snapshot.assets.count == 1 ? snapshot.assets.first : nil) else { return nil }
        
        var marks = marks
        let kind = entryKind(of: fields, asset: asset, marks: &marks)
        let category = AssetEntryCategory(rawValue: fields.code)
        let choices = AssetEntryCategory.choices(for: asset.category, kind: kind)
        if let category, !choices.contains(category) {
            marks.insert(.category)
        }
        let currency = code(fields.currency, fallback: asset.currencyCode, marks: &marks)
        let entry = AssetEntry(
            assetID: asset.id,
            kind: kind,
            category: category.flatMap { choices.contains($0) ? $0 : nil } ?? .other,
            amount: requiredAmount(fields.amount, code: currency, marks: &marks) ?? 0,
            currencyCode: currency,
            day: oneOffDay(parser.day(from: fields.date), marks: &marks),
            note: note(fields.note),
            createdAt: snapshot.today
        )
        return DraftItem(type: .ledgerEntry, record: .ledgerEntry(entry), marks: marks)
    }
    
    private func entryKind(of fields: DraftFields, asset: Asset, marks: inout Set<AIField>) -> AssetEntryKind {
        if let kind = AssetEntryKind(rawValue: fields.direction) {
            return kind
        }
        let fitting = AssetEntryKind.allCases.filter { kind in
            AssetEntryCategory(rawValue: fields.code).map { AssetEntryCategory.choices(for: asset.category, kind: kind).contains($0) } ?? false
        }
        if fitting.count == 1, let kind = fitting.first {
            return kind
        }
        marks.insert(.category)
        return AssetEntryKind.preferred(for: asset.category)
    }
    
    // MARK: - Fields
    
    private func categoryID(of fields: DraftFields, marks: inout Set<AIField>) -> UUID? {
        guard let kind = fields.type.categoryKind, fields.category > 0 else { return nil }
        
        let found = maps.categories[fields.category].flatMap { id in
            snapshot.categories.first { $0.id == id && $0.kind == kind }?.id
        }
        if found == nil {
            marks.insert(.category)
        }
        return found
    }
    
    private func requiredAmount(_ text: String, code: String, marks: inout Set<AIField>) -> Decimal? {
        let value = optionalAmount(text, code: code, marks: &marks)
        if value == nil {
            marks.insert(.amount)
        }
        return value
    }
    
    private func cycle(_ value: String, marks: inout Set<AIField>) -> BillingCycle {
        if let cycle = BillingCycle(rawValue: value) {
            return cycle
        }
        marks.insert(.cycle)
        return .monthly
    }
    
    private func named(_ title: String, _ marks: Set<AIField>) -> Set<AIField> {
        title.isEmpty ? marks.union([.note]) : marks
    }
    
    private func unknownCode<Code>(_ fallback: Code, marks: inout Set<AIField>) -> Code {
        marks.insert(.category)
        return fallback
    }
    
    private func lastDay(_ text: String, after first: Date, marks: inout Set<AIField>) -> Date? {
        guard let last = parser.day(from: text) else { return nil }
        guard last >= first else {
            marks.insert(.date)
            return nil
        }
        return last
    }
    
    private func oneOffDay(_ spoken: Date?, marks: inout Set<AIField>) -> Date {
        guard let spoken else { return start }
        guard spoken <= start else {
            marks.insert(.date)
            return start
        }
        if parser.isOld(spoken, today: start, after: oldAfterDays) {
            marks.insert(.date)
        }
        return spoken
    }
}
