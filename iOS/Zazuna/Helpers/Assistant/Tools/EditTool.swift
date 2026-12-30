//
//  EditTool.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct EditTool: AssistantTool {
    private typealias Stored = (type: DraftType, code: String, categoryKind: CategoryKind?, values: [DraftField: FactValue?])
    private typealias SettingChange = (value: String, before: FactValue?, after: FactValue)
    
    private let switchCodes = ["on", "off"]
    private let percentLimit = 100
    private let recordLimit = 5
    private let journalFields: Set<DraftField> = [.title, .amount, .currency, .date, .category]
    private let chargeFields: Set<DraftField> = [.amount]
    
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        guard let type = op.targetType, type != .imports else { return ToolOutput() }
        guard type != .settings else {
            return ToolOutput(cards: [settingCard(op, snapshot: snapshot).map { .change($0) } ?? .link(LinkCard(screen: screen(of: op.setting)))])
        }
        
        let resolution = AssistantSelector.resolve(op, type: type, maps: maps, snapshot: snapshot)
        guard !resolution.refs.isEmpty else { return nothing(for: op, type: type, maps: maps, snapshot: snapshot) }
        if resolution.refs.count > 1, Self.isBulk(op, type: type) {
            guard let proposal = Self.bulkProposal(for: op, type: type, maps: maps, snapshot: snapshot) else {
                return OpenTool.instead(of: op, maps: maps, snapshot: snapshot)
            }
            let query = AssistantSelector.query(of: op, type: type, maps: maps, calendar: snapshot.calendar)
            return ToolOutput(cards: [.action(bulkCard(proposal, resolution: resolution, isEvery: op.all, query: query, snapshot: snapshot))])
        }
        
        let fields = op.fields ?? DraftFields()
        let refs = resolution.refs.prefix(recordLimit)
        let cards = refs.compactMap { card(of: $0, fields: fields, clear: op.clear, maps: maps, snapshot: snapshot) }
        return ToolOutput(cards: cards, leftOut: resolution.total - refs.count)
    }
    
    static func bulkProposal(for op: AssistantOp, type: TargetType, maps: ContextMaps, snapshot: AssistantSnapshot) -> DraftPayload? {
        guard isBulk(op, type: type), let draftType = DraftType(rawValue: type.rawValue), let kind = draftType.categoryKind else { return nil }
        
        let fields = op.fields ?? DraftFields()
        let category = maps.categories[fields.category].flatMap { snapshot.categories.category(id: $0, kind: kind) }
        guard category != nil || fields.category == 0 else { return nil }
        
        let hasReminder = [.subscription, .bill].contains(draftType) && !fields.reminder.isEmpty
        return DraftPayload(
            id: UUID(),
            type: draftType,
            categoryID: category?.id,
            reminder: hasReminder ? DraftFiller(snapshot: snapshot, maps: maps).reminder(fields.reminder) : nil,
            clears: category == nil ? op.clear : []
        )
    }
    
    static func settled(by proposal: DraftPayload, snapshot: AssistantSnapshot) -> Set<TargetRef> {
        switch proposal.type {
        case .spend: Set(snapshot.spends.filter { proposal.isSettled(on: $0) }.map { .spend($0.id) })
        case .income: Set(snapshot.incomes.filter { proposal.isSettled(on: $0) }.map { .income($0.id) })
        case .subscription, .bill: Set(snapshot.payments.filter { proposal.isSettled(on: $0) }.map { .payment($0.id) })
        default: []
        }
    }
    
    func correction(of ref: TargetRef, to record: DraftFields, maps: ContextMaps, snapshot: AssistantSnapshot) -> AssistantPayload? {
        guard let stored = stored(ref, snapshot: snapshot) else { return nil }
        
        var record = record
        if !stored.values.keys.contains(.title) || DraftDecorator.isSame(record.title, RecordWords.name(text(of: .title, in: stored))) {
            record.title = ""
        }
        if case .repayment(let id) = ref, record.amount == DraftFiller.wholeAmount {
            record.amount = wholeAmount(of: id, snapshot: snapshot).map { "\($0)" } ?? ""
        }
        return card(of: ref, fields: record, clear: [], maps: maps, snapshot: snapshot)
    }
    
    private func nothing(for op: AssistantOp, type: TargetType, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        guard let query = AssistantSelector.query(of: op, type: type, maps: maps, calendar: snapshot.calendar) else {
            return OpenTool.instead(of: op, maps: maps, snapshot: snapshot)
        }
        return ToolOutput(cards: [.action(ActionCard(action: .change, query: query))], isEmpty: true)
    }
    
    // MARK: - Bulk
    
    private static func isBulk(_ op: AssistantOp, type: TargetType) -> Bool {
        guard op.kind == .edit, op.all || op.refs.count > 1, !AssistantSelector.targetsDays(of: op, type: type) else { return false }
        
        let fields = op.fields ?? DraftFields()
        var others = fields
        others.category = 0
        others.reminder = ""
        others.unsure = []
        guard others == DraftFields(type: fields.type), op.clear.allSatisfy({ $0 == .category }) else { return false }
        
        let hasCategory = fields.category > 0 || !op.clear.isEmpty
        return switch type {
        case .spend, .income: hasCategory
        case .subscription, .bill: hasCategory || !fields.reminder.isEmpty
        default: false
        }
    }
    
    private func bulkCard(_ proposal: DraftPayload, resolution: SelectorResolution, isEvery: Bool, query: SearchQuery?, snapshot: AssistantSnapshot) -> ActionCard {
        let settled = Self.settled(by: proposal, snapshot: snapshot)
        let rows = resolution.refs.map { WriteTarget(ref: $0, isAlready: settled.contains($0)) }
        return ActionCard(
            action: .change,
            rows: rows,
            isBulk: rows.contains { !$0.isAlready },
            isEvery: isEvery,
            query: query,
            proposal: proposal,
            total: resolution.isNarrowed ? resolution.total : nil
        )
    }
    
    // MARK: - Records
    
    private func card(of ref: TargetRef, fields: DraftFields, clear: [DraftField], maps: ContextMaps, snapshot: AssistantSnapshot) -> AssistantPayload? {
        change(of: ref, fields: fields, clear: clear, maps: maps, snapshot: snapshot).map { card in
            let isSure = card.proposal?.marks.isEmpty != false || keepsCurrency(ref, fields: fields, snapshot: snapshot)
            return card.lines.isEmpty && isSure ? .link(LinkCard(target: ref)) : .change(card)
        }
    }
    
    private func change(of ref: TargetRef, fields asked: DraftFields, clear: [DraftField], maps: ContextMaps, snapshot: AssistantSnapshot) -> ChangeCard? {
        guard let id = recordID(of: ref), let stored = stored(ref, snapshot: snapshot) else { return nil }
        
        var fields = keepsCurrency(ref, fields: asked, snapshot: snapshot) ? withoutMoney(asked) : editable(asked, of: ref, code: stored.code)
        fields.type = stored.type
        let filler = DraftFiller(snapshot: snapshot, maps: maps)
        let parser = AIValueParser(calendar: snapshot.calendar)
        let day: (String) -> String? = { text in parser.day(from: text).map { snapshot.calendar.dayString(from: $0) } }
        let direction = isDirection(fields.direction, of: stored.type) ? fields.direction : text(of: .direction, in: stored)
        let codes = codes(of: stored.type, direction: direction)
        var marks = filler.marks(of: fields)
        var proposal = DraftPayload(id: id, type: stored.type)
        var lines: [ChangeLine] = []
        let isNew: (DraftField, FactValue) -> Bool = { field, after in
            let before = stored.values[field] ?? nil
            guard before != after else { return false }
            lines.append(ChangeLine(field: .record(field), before: before, after: after))
            return true
        }
        
        let title = filler.name(fields.title)
        if !title.isEmpty, isNew(.title, .text(title)) {
            proposal.title = title
        }
        let note = filler.note(fields.note)
        if !note.isEmpty, isNew(.note, .text(note)) {
            proposal.note = note
        }
        let code = fields.currency.isEmpty ? stored.code : filler.code(fields.currency, fallback: stored.code, marks: &marks)
        if let amount = filler.optionalAmount(fields.amount, code: code, marks: &marks), isNew(.amount, .money(MoneyValue(amount: amount, code: code))) {
            proposal.amount = amount
            proposal.currency = hasParentCurrency(ref) ? "" : code
        } else if code != stored.code, isNew(.currency, .text(code)) {
            proposal.currency = code
        }
        if let date = day(fields.date), isNew(.date, .day(date)) {
            proposal.day = date
        }
        if let date = day(fields.endDate), isNew(.endDate, .day(date)) {
            proposal.endDay = date
        }
        if let date = day(fields.deadline), isNew(.deadline, .day(date)) {
            proposal.deadline = date
        }
        if let date = day(fields.dueDate), isNew(.dueDate, .day(date)) {
            proposal.dueDay = date
        }
        if let cycle = BillingCycle(rawValue: fields.cycle), isNew(.cycle, .text(cycle.rawValue)) {
            proposal.cycle = cycle
        }
        if let kind = stored.categoryKind, fields.category > 0 {
            let category = maps.categories[fields.category].flatMap { snapshot.categories.category(id: $0, kind: kind) }
            if category == nil {
                marks.insert(.category)
            }
            if let category, isNew(.category, .text(category.id.uuidString)) {
                proposal.categoryID = category.id
            }
        }
        if codes.contains(fields.code) {
            proposal.code = isNew(.code, .text(fields.code)) ? fields.code : nil
        } else if !codes.isEmpty, !codes.contains(fields.code.nonEmpty ?? text(of: .code, in: stored)) {
            marks.insert(.category)
        }
        if !direction.isEmpty, isNew(.direction, .text(direction)) {
            proposal.direction = MoveDirection(rawValue: direction)
        }
        if !fields.reminder.isEmpty {
            let reminder = filler.reminder(fields.reminder)
            proposal.reminder = isNew(.reminder, .text(reminder.rawValue)) ? reminder : nil
        }
        for field in clear where clearable(ref, type: stored.type).contains(field) {
            let line = field == .note ? noteField(of: stored.type) : field
            guard let before = stored.values[line] ?? nil, before != .text(""), !lines.contains(where: { $0.field == .record(line) }) else { continue }
            proposal.clears.append(field)
            lines.append(ChangeLine(field: .record(line), before: before))
        }
        
        proposal.marks = AIField.allCases.filter { marks.contains($0) }
        return ChangeCard(target: ref, proposal: proposal, lines: lines)
    }
    
    private func stored(_ ref: TargetRef, snapshot: AssistantSnapshot) -> Stored? {
        let calendar = snapshot.calendar
        let day: (Date?) -> FactValue? = { date in date.map { .day(calendar.dayString(from: $0)) } }
        let money: (Decimal?, String) -> FactValue? = { amount, code in amount.map { .money(MoneyValue(amount: $0, code: code)) } }
        let category: (UUID?) -> FactValue? = { id in id.map { .text($0.uuidString) } }
        
        switch ref {
        case .spend(let id):
            guard let spend = snapshot.spends.first(where: { $0.id == id }) else { return nil }
            return (.spend, spend.currencyCode, .spending, journalValues(of: spend, day: day, money: money, category: category))
        case .income(let id):
            guard let spend = snapshot.incomes.first(where: { $0.id == id }) else { return nil }
            return (.income, spend.currencyCode, .income, journalValues(of: spend, day: day, money: money, category: category))
        case .payment(let id):
            guard let payment = snapshot.payments.first(where: { $0.id == id }) else { return nil }
            let type: DraftType = payment.kind == .subscription ? .subscription : .bill
            return (type, payment.currencyCode, CategoryKind(payment.kind), [
                .title: .text(payment.name),
                .note: .text(payment.purpose),
                .amount: money(payment.amount, payment.currencyCode),
                .currency: .text(payment.currencyCode),
                .date: day(payment.firstBillDate),
                .endDate: day(payment.lastBillDate),
                .cycle: .text(payment.cycle.rawValue),
                .category: category(payment.categoryID),
                .reminder: .text(payment.reminder.rawValue)
            ])
        case .charge(let id, let date):
            guard let payment = snapshot.payments.first(where: { $0.id == id }), let paid = payment.paidAmounts[date] else { return nil }
            let type: DraftType = payment.kind == .subscription ? .subscription : .bill
            return (type, payment.currencyCode, nil, [.amount: .money(MoneyValue(amount: paid, code: payment.currencyCode)), .currency: .text(payment.currencyCode)])
        case .plan(let id):
            guard let plan = snapshot.plans.first(where: { $0.id == id }) else { return nil }
            return (.regularIncome, plan.currencyCode, .income, [
                .title: .text(plan.name),
                .note: .text(plan.note),
                .amount: money(plan.amount, plan.currencyCode),
                .currency: .text(plan.currencyCode),
                .date: day(plan.firstDate),
                .cycle: .text(plan.cycle.rawValue),
                .category: category(plan.categoryID)
            ])
        case .goal(let id):
            guard let goal = snapshot.goals.first(where: { $0.id == id }) else { return nil }
            return (.newGoal, goal.currencyCode, nil, [
                .title: .text(goal.name),
                .note: .text(goal.note),
                .amount: money(goal.target, goal.currencyCode),
                .currency: .text(goal.currencyCode),
                .deadline: day(goal.deadline)
            ])
        case .goalMove(let id):
            guard let move = snapshot.moves.first(where: { $0.id == id }) else { return nil }
            let type: DraftType = move.kind == .withdrawal ? .goalWithdrawal : .goalDeposit
            return (type, move.currencyCode, nil, [
                .note: .text(move.note),
                .amount: money(move.amount, move.currencyCode),
                .currency: .text(move.currencyCode),
                .date: day(move.day)
            ])
        case .debt(let id):
            guard let debt = snapshot.debts.first(where: { $0.id == id }) else { return nil }
            return (.debt, debt.currencyCode, nil, [
                .title: .text(debt.name),
                .note: .text(debt.note),
                .amount: money(debt.amount, debt.currencyCode),
                .currency: .text(debt.currencyCode),
                .dueDate: day(debt.dueDate),
                .code: .text(debt.category.rawValue),
                .direction: .text(debt.kind.rawValue)
            ])
        case .repayment(let id):
            guard let repayment = snapshot.debtPayments.values.flatMap({ $0 }).first(where: { $0.id == id }) else { return nil }
            return (.repayment, repayment.currencyCode, nil, [
                .note: .text(repayment.note),
                .amount: money(repayment.amount, repayment.currencyCode),
                .currency: .text(repayment.currencyCode),
                .date: day(repayment.day)
            ])
        case .asset(let id):
            guard let asset = snapshot.assets.first(where: { $0.id == id }) else { return nil }
            return (.asset, asset.currencyCode, nil, [
                .title: .text(asset.name),
                .note: .text(asset.note),
                .amount: money(asset.amount, asset.currencyCode),
                .currency: .text(asset.currencyCode),
                .code: .text(asset.category.rawValue)
            ])
        case .ledgerEntry(let id):
            guard let entry = snapshot.entries.values.flatMap({ $0 }).first(where: { $0.id == id }) else { return nil }
            return (.ledgerEntry, entry.currencyCode, nil, [
                .note: .text(entry.note),
                .amount: money(entry.amount, entry.currencyCode),
                .currency: .text(entry.currencyCode),
                .date: day(entry.day),
                .code: .text(entry.category.rawValue),
                .direction: .text(entry.kind.rawValue)
            ])
        case .category(let id):
            guard snapshot.categories.contains(where: { $0.id == id }) else { return nil }
            return (.category, "", nil, [.title: .text(snapshot.categoryNames[id] ?? "")])
        case .balanceRecord(let id):
            guard let record = snapshot.balanceRecords.first(where: { $0.id == id }) else { return nil }
            return (.balance, record.currencyCode, nil, [.amount: .money(MoneyValue(amount: record.amount, code: record.currencyCode)), .currency: .text(record.currencyCode)])
        case .expected:
            return nil
        }
    }
    
    private func wholeAmount(of id: UUID, snapshot: AssistantSnapshot) -> Decimal? {
        guard
            let repayments = snapshot.debtPayments.values.first(where: { $0.contains { $0.id == id } }),
            let debt = snapshot.debts.first(where: { $0.id == repayments.first?.debtID })
        else { return nil }
        
        let calculator = DebtCalculator(calendar: snapshot.calendar)
        return calculator.left(of: debt, repaid: calculator.repaid(by: repayments.filter { $0.id != id }))
    }
    
    private func recordID(of ref: TargetRef) -> UUID? {
        guard case .charge(let payment, let day) = ref else { return AssistantSelector.itemID(of: ref) }
        return UUID.charge(payment: payment, day: day)
    }
    
    private func editable(_ fields: DraftFields, of ref: TargetRef, code: String) -> DraftFields {
        switch ref {
        case .spend, .income:
            DraftFields(
                title: fields.title,
                amount: fields.amount,
                currency: fields.currency,
                date: fields.date,
                category: fields.category,
                unsure: fields.unsure.intersection(journalFields)
            )
        case .charge where fields.currency.isEmpty || fields.currency.uppercased() == code:
            DraftFields(amount: fields.amount, unsure: fields.unsure.intersection(chargeFields))
        case .charge:
            DraftFields(unsure: [.currency])
        case .repayment where !fields.currency.isEmpty && fields.currency.uppercased() != code:
            DraftFields(note: fields.note, date: fields.date, unsure: fields.unsure.union([.currency]))
        default:
            fields
        }
    }
    
    private func hasParentCurrency(_ ref: TargetRef) -> Bool {
        switch ref {
        case .charge, .repayment: true
        default: false
        }
    }
    
    private func keepsCurrency(_ ref: TargetRef, fields: DraftFields, snapshot: AssistantSnapshot) -> Bool {
        guard case .debt(let id) = ref, let debt = snapshot.debts.first(where: { $0.id == id }) else { return false }
        return !fields.currency.isEmpty && fields.currency.uppercased() != debt.currencyCode && snapshot.debtPayments[id]?.isEmpty == false
    }
    
    private func withoutMoney(_ fields: DraftFields) -> DraftFields {
        var fields = fields
        fields.amount = ""
        fields.currency = ""
        fields.unsure.subtract([.amount, .currency])
        return fields
    }
    
    private func journalValues(
        of spend: Spend,
        day: (Date?) -> FactValue?,
        money: (Decimal?, String) -> FactValue?,
        category: (UUID?) -> FactValue?
    ) -> [DraftField: FactValue?] {
        [
            .title: .text(spend.note),
            .amount: money(spend.amount, spend.currencyCode),
            .currency: .text(spend.currencyCode),
            .date: day(spend.day),
            .category: category(spend.categoryID)
        ]
    }
    
    private func clearable(_ ref: TargetRef, type: DraftType) -> [DraftField] {
        if case .charge = ref { return [] }
        return switch type {
        case .spend, .income: [.note, .category]
        case .subscription, .bill: [.note, .amount, .category, .endDate]
        case .newGoal: [.amount, .deadline]
        case .debt: [.dueDate]
        case .asset: [.note, .amount]
        default: []
        }
    }
    
    private func noteField(of type: DraftType) -> DraftField {
        type == .spend || type == .income ? .title : .note
    }
    
    private func text(of field: DraftField, in stored: Stored) -> String {
        guard case .text(let text)? = stored.values[field] ?? nil else { return "" }
        return text
    }
    
    private func isDirection(_ direction: String, of type: DraftType) -> Bool {
        switch type {
        case .debt: DebtKind(rawValue: direction) != nil
        case .ledgerEntry: AssetEntryKind(rawValue: direction) != nil
        default: false
        }
    }
    
    private func codes(of type: DraftType, direction: String) -> [String] {
        switch type {
        case .debt: DebtCategory.choices(for: DebtKind(rawValue: direction) ?? .borrowed).map(\.rawValue)
        case .asset: AssetCategory.allCases.map(\.rawValue)
        case .ledgerEntry: AssetEntryCategory.allCases.map(\.rawValue)
        default: []
        }
    }
    
    // MARK: - Settings
    
    private func settingCard(_ op: AssistantOp, snapshot: AssistantSnapshot) -> ChangeCard? {
        guard let key = op.setting, let change = settingChange(key, value: op.value, snapshot: snapshot) else { return nil }
        return ChangeCard(setting: key, value: change.value, lines: [ChangeLine(field: .setting(key), before: change.before, after: change.after)])
    }
    
    private func settingChange(_ key: SettingKey, value: String, snapshot: AssistantSnapshot) -> SettingChange? {
        let settings = snapshot.settings
        let code = value.trimmingCharacters(in: .whitespaces).lowercased()
        
        switch key {
        case .name:
            let name = AuthValidator.normalizedName(value)
            guard !name.isEmpty else { return nil }
            return (name, snapshot.name.map { .text($0) }, .text(name))
        case .theme:
            guard let theme = AppTheme(rawValue: code) else { return nil }
            return (theme.rawValue, .text(settings.theme.rawValue), .text(theme.rawValue))
        case .accent:
            guard let accent = AccentColor(rawValue: code) else { return nil }
            return (accent.rawValue, .text(settings.accent.rawValue), .text(accent.rawValue))
        case .appIcon:
            guard let icon = AppIcon(rawValue: code) else { return nil }
            return (icon.rawValue, .text(settings.appIcon.rawValue), .text(icon.rawValue))
        case .backgroundAnimation:
            return switchChange(code, current: settings.isBackgroundAnimated)
        case .haptics:
            return switchChange(code, current: settings.isHapticsOn)
        case .balance:
            return switchChange(code, current: snapshot.isBalanceOn)
        case .backgroundIntensity:
            guard let percent = Int(code.replacingOccurrences(of: "%", with: "")), (0...percentLimit).contains(percent) else { return nil }
            let current = Int((settings.backgroundIntensity * Double(percentLimit)).rounded())
            return (String(percent), .percent(current), .percent(percent))
        case .language:
            guard let language = Language.available(in: .main, current: settings.languageID).first(where: { $0.id.lowercased() == code }) else { return nil }
            return (language.id, .text(settings.languageID), .text(language.id))
        case .mainCurrency:
            guard snapshot.knownCodes.contains(code.uppercased()) else { return nil }
            return (code.uppercased(), .text(snapshot.currency.baseCode), .text(code.uppercased()))
        case .entryCurrency:
            let choice = code == AssistantSettings.mainEntry ? code : code.uppercased()
            guard choice == AssistantSettings.mainEntry || snapshot.knownCodes.contains(choice) else { return nil }
            return (choice, .text(settings.entryCode), .text(choice))
        }
    }
    
    private func screen(of setting: SettingKey?) -> AssistantScreen {
        switch setting {
        case .name: .account
        case .theme, .accent, .appIcon, .backgroundAnimation, .backgroundIntensity: .appearance
        case .balance: .balance
        case .language: .language
        case .mainCurrency: .currency
        case .entryCurrency: .entryCurrency
        case .haptics, nil: .settings
        }
    }
    
    private func switchChange(_ code: String, current: Bool) -> SettingChange? {
        guard switchCodes.contains(code) else { return nil }
        return (code, .text(current ? "on" : "off"), .text(code))
    }
}
