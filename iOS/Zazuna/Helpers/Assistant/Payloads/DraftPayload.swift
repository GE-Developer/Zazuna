//
//  DraftPayload.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct DraftPayload: Sendable, Equatable {
    var id: UUID
    var type: DraftType
    var title = ""
    var note = ""
    var amount: Decimal?
    var saved: Decimal?
    var currency = ""
    var day = ""
    var endDay = ""
    var deadline = ""
    var dueDay = ""
    var cycle: BillingCycle?
    var categoryID: UUID?
    var goalID: UUID?
    var assetID: UUID?
    var debtID: UUID?
    var code: String?
    var direction: MoveDirection?
    var reminder: ReminderOffset?
    var clears: [DraftField] = []
    var marks: [AIField] = []
    var duplicate: String?
    var needsGoal = false
    var done = false
    
    var isPlainExpense: Bool {
        type == .spend && marks.isEmpty && duplicate == nil
    }
    
    var createdRef: TargetRef? {
        switch type {
        case .spend: .spend(id)
        case .income: .income(id)
        case .subscription, .bill: .payment(id)
        case .regularIncome: .plan(id)
        case .newGoal: .goal(id)
        case .goalDeposit, .goalWithdrawal: .goalMove(id)
        case .debt: .debt(id)
        case .repayment: .repayment(id)
        case .asset: .asset(id)
        case .ledgerEntry: .ledgerEntry(id)
        case .category, .balance: nil
        }
    }
    
    var markedDone: DraftPayload {
        DraftPayload(id: id, type: type, done: true)
    }
}

extension DraftPayload: Codable {
    private enum CodingKeys: String, CodingKey {
        case id
        case type
        case title
        case note
        case amount
        case saved
        case currency
        case day
        case endDay
        case deadline
        case dueDay
        case cycle
        case categoryID
        case goalID
        case assetID
        case debtID
        case code
        case direction
        case reminder
        case clears
        case marks
        case duplicate
        case needsGoal
        case done
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        type = try container.decode(DraftType.self, forKey: .type)
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
        amount = container.decodeDecimal(forKey: .amount)
        saved = container.decodeDecimal(forKey: .saved)
        currency = try container.decodeIfPresent(String.self, forKey: .currency) ?? ""
        day = try container.decodeIfPresent(String.self, forKey: .day) ?? ""
        endDay = try container.decodeIfPresent(String.self, forKey: .endDay) ?? ""
        deadline = try container.decodeIfPresent(String.self, forKey: .deadline) ?? ""
        dueDay = try container.decodeIfPresent(String.self, forKey: .dueDay) ?? ""
        cycle = try container.decodeIfPresent(BillingCycle.self, forKey: .cycle)
        categoryID = try container.decodeIfPresent(UUID.self, forKey: .categoryID)
        goalID = try container.decodeIfPresent(UUID.self, forKey: .goalID)
        assetID = try container.decodeIfPresent(UUID.self, forKey: .assetID)
        debtID = try container.decodeIfPresent(UUID.self, forKey: .debtID)
        code = try container.decodeIfPresent(String.self, forKey: .code)
        direction = try container.decodeIfPresent(MoveDirection.self, forKey: .direction)
        reminder = try container.decodeIfPresent(ReminderOffset.self, forKey: .reminder)
        clears = try container.decodeIfPresent([DraftField].self, forKey: .clears) ?? []
        marks = try container.decodeIfPresent([AIField].self, forKey: .marks) ?? []
        duplicate = try container.decodeIfPresent(String.self, forKey: .duplicate)
        needsGoal = try container.decodeIfPresent(Bool.self, forKey: .needsGoal) ?? false
        done = try container.decodeIfPresent(Bool.self, forKey: .done) ?? false
    }
    
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(type, forKey: .type)
        try container.encode(title, forKey: .title)
        try container.encode(note, forKey: .note)
        try container.encodeDecimal(amount, forKey: .amount)
        try container.encodeDecimal(saved, forKey: .saved)
        try container.encode(currency, forKey: .currency)
        try container.encode(day, forKey: .day)
        try container.encode(endDay, forKey: .endDay)
        try container.encode(deadline, forKey: .deadline)
        try container.encode(dueDay, forKey: .dueDay)
        try container.encodeIfPresent(cycle, forKey: .cycle)
        try container.encodeIfPresent(categoryID, forKey: .categoryID)
        try container.encodeIfPresent(goalID, forKey: .goalID)
        try container.encodeIfPresent(assetID, forKey: .assetID)
        try container.encodeIfPresent(debtID, forKey: .debtID)
        try container.encodeIfPresent(code, forKey: .code)
        try container.encodeIfPresent(direction, forKey: .direction)
        try container.encodeIfPresent(reminder, forKey: .reminder)
        try container.encode(clears, forKey: .clears)
        try container.encode(marks, forKey: .marks)
        try container.encodeIfPresent(duplicate, forKey: .duplicate)
        try container.encode(needsGoal, forKey: .needsGoal)
        try container.encode(done, forKey: .done)
    }
}
