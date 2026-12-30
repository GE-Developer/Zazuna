//
//  ImportReviewBuilder.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ImportReviewBuilder: Sendable {
    struct Source: Sendable {
        let index: Int
        let hash: String
        let statement: AIStatement
    }
    
    struct Existing: Sendable {
        var spends: [Spend] = []
        var payments: [Payment] = []
        var keptIDs: Set<UUID> = []
    }
    
    var catalog = ServiceCatalog.shared
    
    let calendar: Calendar
    let knownCodes: Set<String>
    let entryCode: String
    let categories: [Int: AICategoryRef]
    let today: Date
    
    private let periodSlackDays = 3
    private let scheduleSlackDays = 3
    private let pairSlackDays = 2
    private let refundWindowDays = 60
    private let nameMatchTolerance: Decimal = 0.15
    private let amountTolerance: Decimal = 0.01
    private let minNameMatchLength = 3
    
    func drafts(parts: [(part: ImportPart, answer: ImportPartAnswer)], sources: [Int: Source], existing: Existing) -> [ImportDraft] {
        var drafts: [ImportDraft] = []
        var seen: Set<UUID> = []
        let present = Set(existing.spends.map(\.id) + existing.payments.map(\.id))
        let importDay = calendar.dayString(from: today)
        var occurrences: [String: Int] = [:]
        let parser = AIValueParser(calendar: calendar)
        let read = Set(parts.map { "\($0.part.file)|\($0.part.span.upperBound)|\($0.part.images.isEmpty)" })
        
        for (part, answer) in parts {
            guard let source = sources[part.file] else { continue }
            let previousWasRead = read.contains("\(part.file)|\(part.span.lowerBound)|false")
            for row in answer.transactions {
                if part.overlapsPrevious, row.image == 0, previousWasRead { continue }
                guard let amount = parser.amount(from: row.amount), let day = parser.day(from: row.date),
                      row.direction == "in" || row.direction == "out" else { continue }
                
                var marks: Set<AIField> = []
                let currency = resolvedCurrency(row.currency, source: source, marks: &marks)
                if isOutsidePeriod(day, of: source.statement) {
                    marks.insert(.date)
                }
                let isIncome = row.direction == "in"
                let kindKey = isIncome ? CategoryKind.income : CategoryKind.spending
                let category = categories[row.category].flatMap { $0.kind == kindKey ? $0.id : nil }
                
                let key: String
                let scope: String
                if row.row >= 0, part.rows.contains(row.row) {
                    key = "r/\(row.row)"
                    scope = part.id.uuidString
                } else {
                    key = "c/\(calendar.dayString(from: day))/\(amount)/\(currency)/\(row.direction)/\(row.name.searchKey)"
                    scope = String(part.file)
                }
                let occurrence = occurrences["\(scope)|\(key)", default: 0]
                occurrences["\(scope)|\(key)"] = occurrence + 1
                let id = recordID(.imported(file: source.hash, row: "\(key)/\(occurrence)"), kept: existing.keptIDs, present: present)
                guard seen.insert(id).inserted else { continue }
                
                let spend = Spend(
                    id: id,
                    kind: isIncome ? .income : .spending,
                    amount: amount,
                    currencyCode: currency,
                    day: day,
                    categoryID: category,
                    note: String(holderName(row.name, statement: source.statement).prefix(Metrics.nameLimit)),
                    createdAt: today,
                    importDay: importDay
                )
                let exclusion: ImportDraft.Exclusion? = if row.pending {
                    .pending
                } else if row.kind == "own_transfer" {
                    .ownTransfer
                } else if row.kind == "cash_withdrawal", !isIncome {
                    .cash
                } else {
                    nil
                }
                drafts.append(ImportDraft(id: id, file: part.file, spend: spend, exclusion: exclusion, isIncluded: false, marks: marks, kind: row.kind))
            }
            
            for subscription in answer.subscriptions {
                guard let draft = paymentDraft(subscription, source: source, parser: parser, importDay: importDay, kept: existing.keptIDs, present: present), seen.insert(draft.id).inserted else { continue }
                drafts.append(draft)
            }
        }
        
        markExisting(&drafts, existing: existing)
        markScheduled(&drafts, payments: existing.payments)
        markOwnTransferPairs(&drafts)
        markRefunds(&drafts)
        markDuplicatesAcrossFiles(&drafts)
        
        for index in drafts.indices {
            drafts[index].isIncluded = drafts[index].exclusion == nil
        }
        return drafts.sorted { ($0.spend?.day ?? $0.payment?.firstBillDate ?? .distantPast) > ($1.spend?.day ?? $1.payment?.firstBillDate ?? .distantPast) }
    }
    
    static func merged(_ built: [ImportDraft], with previous: [ImportDraft]) -> [ImportDraft] {
        let previous = Dictionary(previous.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        
        return built.map { draft in
            guard let old = previous[draft.id] else { return draft }
            var kept = draft
            kept.marks = old.marks
            kept.spend?.categoryID = old.spend?.categoryID
            if let code = old.spend?.currencyCode {
                kept.spend?.currencyCode = code
            }
            if let code = old.payment?.currencyCode {
                kept.payment?.currencyCode = code
            }
            if old.exclusion == draft.exclusion {
                kept.isIncluded = old.isIncluded
            } else if old.exclusion == .inApp(nil), draft.exclusion != nil {
                kept.exclusion = old.exclusion
                kept.isIncluded = false
            }
            return kept
        }
    }
    
    static func likeThisKey(of draft: ImportDraft) -> String? {
        guard let spend = draft.spend else { return nil }
        let letters = spend.note.lettersKey
        return letters.isEmpty ? nil : "\(spend.kind.rawValue)|\(letters)"
    }
    
    static func likeThisCounts(of drafts: [ImportDraft]) -> [String: Int] {
        drafts.reduce(into: [:]) { counts, draft in
            if let key = likeThisKey(of: draft) {
                counts[key, default: 0] += 1
            }
        }
    }
    
    // MARK: - Records
    
    private func paymentDraft(_ subscription: ImportPartSubscription, source: Source, parser: AIValueParser, importDay: String, kept: Set<UUID>, present: Set<UUID>) -> ImportDraft? {
        let name = String(subscription.name.prefix(Metrics.nameLimit))
        guard !name.isEmpty else { return nil }
        var marks: Set<AIField> = []
        let currency = resolvedCurrency(subscription.currency, source: source, marks: &marks)
        let amount = parser.amount(from: subscription.amount)
        if amount == nil {
            marks.insert(.amount)
        }
        let cycle = BillingCycle(rawValue: subscription.cycle) ?? {
            marks.insert(.cycle)
            return .monthly
        }()
        let next = parser.day(from: subscription.nextDate)
        if next == nil {
            marks.insert(.date)
        }
        let category = categories[subscription.category]
        let kind: PaymentKind = category?.kind == .expense ? .expense : .subscription
        let id = recordID(.imported(file: source.hash, row: "s/\(name.searchKey)"), kept: kept, present: present)
        let payment = Payment(
            id: id,
            kind: kind,
            name: name,
            amount: amount,
            currencyCode: currency,
            cycle: cycle,
            firstBillDate: next ?? calendar.startOfDay(for: today),
            categoryID: category.flatMap { $0.kind == CategoryKind(kind) ? $0.id : nil },
            importDay: importDay
        )
        return ImportDraft(id: id, file: source.index, payment: payment, exclusion: subscription.active ? nil : .ended, isIncluded: false, marks: marks, kind: "subscription")
    }
    
    private func recordID(_ stable: UUID, kept: Set<UUID>, present: Set<UUID>) -> UUID {
        var id = stable
        while kept.contains(id), !present.contains(id) {
            id = .importedAgain(id)
        }
        return id
    }
    
    private func holderName(_ name: String, statement: AIStatement) -> String {
        guard name.contains(ImportHolder.placeholder) else { return name }
        return name.replacingOccurrences(of: ImportHolder.placeholder, with: statement.holder.first ?? "").trimmingCharacters(in: .whitespaces)
    }
    
    private func resolvedCurrency(_ value: String, source: Source, marks: inout Set<AIField>) -> String {
        let code = value.uppercased()
        if knownCodes.contains(code) {
            return code
        }
        let statement = source.statement.currency.uppercased()
        if knownCodes.contains(statement) {
            return statement
        }
        marks.insert(.currency)
        return entryCode
    }
    
    private func isOutsidePeriod(_ day: Date, of statement: AIStatement) -> Bool {
        let parser = AIValueParser(calendar: calendar)
        if let from = parser.day(from: statement.from), let start = calendar.date(byAdding: .day, value: -periodSlackDays, to: from), day < start {
            return true
        }
        if let to = parser.day(from: statement.to), let end = calendar.date(byAdding: .day, value: periodSlackDays, to: to), day > end {
            return true
        }
        return day > calendar.startOfDay(for: today)
    }
    
    // MARK: - Checks
    
    private func markExisting(_ drafts: inout [ImportDraft], existing: Existing) {
        let ids = Set(existing.spends.map(\.id) + existing.payments.map(\.id))
        var index: [String: [(id: UUID, day: Date)]] = [:]
        for spend in existing.spends {
            index[contentKey(spend), default: []].append((spend.id, spend.day))
        }
        var used: Set<UUID> = []
        let names = existing.payments.filter { !$0.isArchived }.map(\.name)
        
        for position in drafts.indices where drafts[position].exclusion == nil || drafts[position].exclusion == .cash {
            if let spend = drafts[position].spend {
                if ids.contains(spend.id) {
                    used.insert(spend.id)
                    drafts[position].exclusion = .inApp(nil)
                } else if let twin = (index[contentKey(spend)] ?? []).first(where: { !used.contains($0.id) && days(between: $0.day, and: spend.day) <= 1 }) {
                    used.insert(twin.id)
                    drafts[position].exclusion = .inApp(nil)
                }
            } else if let payment = drafts[position].payment {
                if names.contains(where: { $0.searchKey == payment.name.searchKey || catalog.isSame($0, payment.name, for: payment.kind) }) {
                    drafts[position].exclusion = .inApp(payment.name)
                } else if ids.contains(payment.id) {
                    drafts[position].exclusion = .inApp(nil)
                }
            }
        }
    }
    
    private func markScheduled(_ drafts: inout [ImportDraft], payments: [Payment]) {
        let outgoing = drafts.indices.filter { drafts[$0].exclusion == nil && drafts[$0].spend?.kind == .spending }
        guard let first = outgoing.compactMap({ drafts[$0].spend?.day }).min(),
              let last = outgoing.compactMap({ drafts[$0].spend?.day }).max(),
              let start = calendar.date(byAdding: .day, value: -scheduleSlackDays, to: first),
              let end = calendar.date(byAdding: .day, value: scheduleSlackDays + 1, to: last) else { return }
        
        let recurrence = RecurrenceCalculator(calendar: calendar)
        let schedules: [(payment: Payment, days: [Date])] = payments.compactMap { payment in
            guard !payment.isArchived, payment.amount != nil else { return nil }
            let days = recurrence.dueDates(for: payment, from: start, until: end)
            return days.isEmpty ? nil : (payment, days)
        }
        guard !schedules.isEmpty else { return }
        
        var taken: Set<String> = []
        for position in outgoing {
            guard let spend = drafts[position].spend else { continue }
            let name = spend.note.searchKey
            var found: (payment: Payment, day: Date)?
            for schedule in schedules {
                guard schedule.payment.currencyCode == spend.currencyCode, let price = schedule.payment.amount, price > 0 else { continue }
                let paymentName = schedule.payment.name.searchKey
                let named = paymentName.count >= minNameMatchLength
                    && (name.contains(paymentName) || (name.count >= minNameMatchLength && paymentName.contains(name)))
                guard abs(spend.amount - price) / price <= (named ? nameMatchTolerance : amountTolerance) else { continue }
                if let due = schedule.days.first(where: { days(between: $0, and: spend.day) <= scheduleSlackDays && !taken.contains("\(schedule.payment.id)|\($0)") }) {
                    found = (schedule.payment, due)
                    break
                }
            }
            if let found {
                taken.insert("\(found.payment.id)|\(found.day)")
                drafts[position].exclusion = .inApp(found.payment.name)
            }
        }
    }
    
    private func markOwnTransferPairs(_ drafts: inout [ImportDraft]) {
        var used: Set<Int> = []
        let transferKinds: Set<String> = ["transfer_out", "transfer_in", "other"]
        let candidates = drafts.indices.filter { drafts[$0].exclusion == nil && drafts[$0].spend != nil && transferKinds.contains(drafts[$0].kind) }
        for out in candidates where drafts[out].spend?.kind == .spending && !used.contains(out) {
            guard let spend = drafts[out].spend else { continue }
            let partner = candidates.first { other in
                guard !used.contains(other), other != out, drafts[other].file != drafts[out].file,
                      let income = drafts[other].spend, income.kind == .income else { return false }
                return income.currencyCode == spend.currencyCode && income.amount == spend.amount && days(between: income.day, and: spend.day) <= pairSlackDays
            }
            if let partner {
                used.insert(out)
                used.insert(partner)
                drafts[out].exclusion = .ownTransfer
                drafts[partner].exclusion = .ownTransfer
            }
        }
    }
    
    private func markRefunds(_ drafts: inout [ImportDraft]) {
        var used: Set<Int> = []
        let open = drafts.indices.filter { drafts[$0].exclusion == nil && drafts[$0].spend != nil }
        for refund in open where drafts[refund].spend?.kind == .income && drafts[refund].kind == "refund" {
            guard let income = drafts[refund].spend, let word = firstWord(income.note), !word.isEmpty else { continue }
            let purchase = open.first { other in
                guard !used.contains(other), other != refund, let spend = drafts[other].spend, spend.kind == .spending else { return false }
                let gap = calendar.dateComponents([.day], from: spend.day, to: income.day).day ?? -1
                return spend.currencyCode == income.currencyCode && spend.amount == income.amount
                    && (0...refundWindowDays).contains(gap) && firstWord(spend.note) == word
            }
            if let purchase {
                used.insert(refund)
                used.insert(purchase)
                drafts[refund].exclusion = .refunded
                drafts[purchase].exclusion = .refunded
            }
        }
    }
    
    private func markDuplicatesAcrossFiles(_ drafts: inout [ImportDraft]) {
        var used: Set<Int> = []
        let open = drafts.indices.filter { drafts[$0].exclusion == nil && drafts[$0].spend != nil }
        for later in open {
            guard let spend = drafts[later].spend else { continue }
            let twin = open.first { earlier in
                guard !used.contains(earlier), drafts[earlier].file < drafts[later].file, let other = drafts[earlier].spend else { return false }
                return other.kind == spend.kind && other.currencyCode == spend.currencyCode && other.amount == spend.amount
                    && days(between: other.day, and: spend.day) <= 1
            }
            if let twin {
                used.insert(twin)
                drafts[later].exclusion = .duplicate
            }
        }
    }
    
    // MARK: - Helpers
    
    private func contentKey(_ spend: Spend) -> String {
        "\(spend.kind.rawValue)|\(spend.currencyCode)|\(spend.amount)"
    }
    
    private func days(between first: Date, and second: Date) -> Int {
        abs(calendar.dateComponents([.day], from: calendar.startOfDay(for: first), to: calendar.startOfDay(for: second)).day ?? .max)
    }
    
    private func firstWord(_ text: String) -> String? {
        text.folded
            .split { !$0.isLetter && !$0.isNumber }
            .first
            .map { String($0) }
    }
}
