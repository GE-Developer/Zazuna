//
//  AssistantCorrectionTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AssistantCorrectionTests {
    private let today = Fixture.moment("2026-12-15", 15)
    private let day = "2026-12-15"
    private let transport = PaymentCategory(kind: .spending, sortOrder: 0)
    private let messageID = UUID()
    
    // MARK: - Not Saved Yet
    
    @Test func onlyTheCorrectedDraftIsSwapped() throws {
        let coffee = draft("Coffee", 5)
        var taxi = draft("Taxi", 10)
        taxi.categoryID = transport.id
        let output = corrected(DraftFields(title: "taxi", amount: "15"), of: [coffee, taxi])
        let drafts = try #require(shown(in: output))
        
        #expect(output.replacedID == messageID)
        #expect(drafts.map(\.id) == [coffee.id, taxi.id])
        #expect(drafts.map(\.amount) == [5, 15])
        #expect(drafts[0] == coffee)
        #expect(drafts[1].categoryID == transport.id)
        #expect(drafts[1].duplicate == nil)
    }
    
    @Test func theOnlyDraftIsSwappedWhateverItBecomes() throws {
        let gym = draft("Gym", 40)
        let output = corrected(DraftFields(type: .subscription, title: "Gym", amount: "40", date: day, cycle: "monthly"), of: [gym])
        let drafts = try #require(shown(in: output))
        
        #expect(output.replacedID == messageID)
        #expect(drafts.map(\.type) == [.subscription])
        #expect(drafts.first?.id != gym.id)
    }
    
    @Test func aDraftOfAnotherTypeIsFoundByItsName() throws {
        let coffee = draft("Coffee", 5)
        let bonus = draft("Bonus", 100)
        let output = corrected(DraftFields(type: .income, title: "Bonus", amount: "100", date: day), of: [coffee, bonus])
        let drafts = try #require(shown(in: output))
        
        #expect(output.replacedID == messageID)
        #expect(drafts.map(\.type) == [.spend, .income])
        #expect(drafts.map(\.title) == ["Coffee", "Bonus"])
    }
    
    @Test func theNameComesBeforeTheType() throws {
        let coffee = draft("Coffee", 5)
        let refund = DraftPayload(id: UUID(), type: .income, title: "Refund", amount: 20, currency: "RUB", day: day)
        let output = corrected(DraftFields(type: .income, title: "coffee", amount: "5", date: day), of: [coffee, refund])
        let drafts = try #require(shown(in: output))
        
        #expect(output.replacedID == messageID)
        #expect(drafts.map(\.title) == ["coffee", "Refund"])
        #expect(drafts.map(\.type) == [.income, .income])
        #expect(drafts[0].id != coffee.id)
        #expect(drafts[1] == refund)
    }
    
    @Test func theTypeTellsNamesakesApart() throws {
        let ride = draft("Taxi", 10)
        let refund = DraftPayload(id: UUID(), type: .income, title: "Taxi", amount: 20, currency: "RUB", day: day)
        let output = corrected(DraftFields(title: "Taxi", amount: "15", date: day), of: [draft("Coffee", 5), ride, refund])
        let drafts = try #require(shown(in: output))
        
        #expect(output.replacedID == messageID)
        #expect(drafts.map(\.amount) == [5, 15, 20])
        #expect(drafts[1].id == ride.id)
    }
    
    @Test func aDraftWithoutATitleIsFoundByItsParent() throws {
        let trip = Goal(name: "Trip", currencyCode: "RUB")
        let car = Goal(name: "Car", currencyCode: "RUB")
        let deposits = [trip, car].map { DraftPayload(id: UUID(), type: .goalDeposit, amount: 100, currency: "RUB", day: day, goalID: $0.id, direction: .deposit) }
        let snapshot = AssistantSnapshot.reading(today: today, goals: [trip, car])
        let record = DraftFields(type: .goalDeposit, amount: "200", goal: 2)
        let output = corrected(record, of: deposits, maps: ContextMaps(goals: [1: trip.id, 2: car.id]), in: snapshot)
        
        #expect(try #require(shown(in: output)).map(\.amount) == [100, 200])
        #expect(output.replacedID == messageID)
    }
    
    @Test func withoutAClearMatchTheOldCardStays() throws {
        let rides = [draft("Taxi", 10), draft("Taxi", 20)]
        let cases = [
            corrected(DraftFields(title: "Taxi", amount: "15"), of: rides),
            corrected(DraftFields(title: "Coffee", amount: "15"), of: rides),
            corrected(DraftFields(type: .income, title: "Taxi", amount: "15"), of: rides)
        ]
        
        for output in cases {
            let drafts = try #require(shown(in: output))
            #expect(drafts.map(\.amount) == [15])
            #expect(!rides.map(\.id).contains(drafts[0].id))
            #expect(output.replacedID == nil)
        }
    }
    
    @Test func ofTwoNamesakesNeitherIsTakenForAThirdDraft() throws {
        let refund = DraftPayload(id: UUID(), type: .income, title: "Refund", amount: 20, currency: "RUB", day: day)
        let output = corrected(DraftFields(type: .income, title: "Taxi", amount: "15"), of: [draft("Taxi", 10), draft("Taxi", 15), refund])
        let drafts = try #require(shown(in: output))
        
        #expect(drafts.map(\.title) == ["Taxi"])
        #expect(drafts[0].id != refund.id)
        #expect(output.replacedID == nil)
    }
    
    @Test func whatTheWordsLeaveOutStaysAsItWas() throws {
        var coffee = draft("Coffee", 5)
        coffee.currency = "EUR"
        coffee.day = "2026-12-14"
        let sum = try #require(shown(in: corrected(DraftFields(title: "Coffee", amount: "6"), of: [coffee]))?.first)
        let type = try #require(shown(in: corrected(DraftFields(type: .income, title: "Coffee", amount: "5"), of: [coffee]))?.first)
        let named = try #require(shown(in: corrected(DraftFields(title: "Coffee", amount: "6", currency: "USD", date: day), of: [coffee]))?.first)
        
        #expect([sum.currency, type.currency, named.currency] == ["EUR", "EUR", "USD"])
        #expect([sum.day, type.day, named.day] == ["2026-12-14", "2026-12-14", day])
        #expect(sum.amount == 6)
        #expect(type.type == .income)
    }
    
    @Test func withASavedNeighbourTheDraftIsStillSwapped() throws {
        let coffee = spend("Coffee", 5)
        let saved = added(coffee.id, .spend)
        let taxi = draft("Taxi", 10)
        let output = corrected(DraftFields(title: "Taxi", amount: "15"), of: [saved, taxi], in: .reading(today: today, spends: [coffee]))
        let drafts = try #require(shown(in: output))
        
        #expect(drafts.map(\.id) == [coffee.id, taxi.id])
        #expect(drafts[0] == saved)
        #expect(drafts[1].amount == 15)
        #expect(output.replacedID == messageID)
    }
    
    @Test func withASavedNeighbourADraftOfAnotherTypeIsStillSwapped() throws {
        let coffee = spend("Coffee", 5)
        let saved = added(coffee.id, .spend)
        let gym = draft("Gym", 40)
        let record = DraftFields(type: .subscription, title: "Gym", amount: "40", date: day, cycle: "monthly")
        let output = corrected(record, of: [saved, gym], in: .reading(today: today, spends: [coffee]))
        let drafts = try #require(shown(in: output))
        
        #expect(output.replacedID == messageID)
        #expect(drafts.map(\.type) == [.spend, .subscription])
        #expect(drafts[0] == saved)
        #expect(drafts[1].id != gym.id)
        #expect(!drafts[1].done)
    }
    
    @Test func aDraftOfAnEarlierCardIsFoundByItsName() throws {
        let coffee = draft("Coffee", 5)
        let taxi = draft("Taxi", 10)
        let snapshot = posting([taxi], after: [coffee], in: .reading(today: today))
        let output = replaced(DraftFields(title: "Coffee", amount: "6"), in: snapshot)
        let drafts = try #require(shown(in: output))
        
        #expect(drafts.map(\.id) == [coffee.id])
        #expect(drafts.map(\.amount) == [6])
        #expect(output.replacedID == snapshot.postedDrafts.last?.messageID)
    }
    
    @Test func aNewNameForTheLastDraftIsNoOtherRecord() throws {
        let tea = draft("Tea", 4)
        let output = replaced(DraftFields(title: "Coffee", amount: "4"), in: posting([tea], after: [draft("Coffee", 5)], in: .reading(today: today)))
        let drafts = try #require(shown(in: output))
        
        #expect(output.replacedID == messageID)
        #expect(drafts.map(\.id) == [tea.id])
        #expect(drafts.map(\.title) == ["Coffee"])
    }
    
    @Test func anotherTypeUnderAnEarlierNameLeavesTheLastDraftAlone() throws {
        let taxi = draft("Taxi", 10)
        let record = DraftFields(type: .income, title: "Coffee", amount: "5")
        let output = replaced(record, in: posting([taxi], after: [draft("Coffee", 5)], in: .reading(today: today)))
        
        #expect(try #require(shown(in: output)).map(\.type) == [.income])
        #expect(output.replacedID == nil)
    }
    
    // MARK: - Saved Already
    
    @Test func aSavedRecordOfAnEarlierCardIsEditedAndTheLastDraftStays() {
        let coffee = spend("Coffee", 5)
        let taxi = spend("Taxi", 10)
        let snapshot = AssistantSnapshot.reading(today: today, spends: [coffee, taxi])
        let expected: [AssistantPayload] = [.change(ChangeCard(
            target: .spend(coffee.id),
            proposal: DraftPayload(id: coffee.id, type: .spend, amount: 6, currency: "RUB"),
            lines: [ChangeLine(field: .record(.amount), before: rubles(5), after: rubles(6))]
        ))]
        
        for last in [draft("Taxi", 10), added(taxi.id, .spend)] {
            let output = replaced(DraftFields(title: "coffee", amount: "6"), in: posting([last], after: [added(coffee.id, .spend)], in: snapshot))
            
            #expect(output.cards == expected)
            #expect(output.replacedID == nil)
        }
    }
    
    @Test func aSavedChildThatMovesToAnotherParentIsMadeAnew() throws {
        let trip = Goal(name: "Trip", currencyCode: "RUB")
        let car = Goal(name: "Car", currencyCode: "RUB")
        let move = GoalMove(goalID: trip.id, amount: 100, currencyCode: "EUR", day: Fixture.day("2026-12-14"), note: "Bonus")
        let anna = Debt(name: "Anna", amount: 300, currencyCode: "RUB")
        let mike = Debt(name: "Mike", amount: 300, currencyCode: "RUB")
        let repayment = DebtPayment(debtID: anna.id, amount: 50, currencyCode: "RUB", day: Fixture.day(day))
        let flat = Asset(name: "Flat", currencyCode: "RUB")
        let house = Asset(name: "House", currencyCode: "RUB")
        let entry = Fixture.entry(.income, 700, on: day, assetID: flat.id)
        let snapshot = AssistantSnapshot.reading(
            today: today,
            goals: [trip, car],
            moves: [move],
            debts: [anna, mike],
            debtPayments: [anna.id: [repayment]],
            assets: [flat, house],
            entries: [flat.id: [entry]]
        )
        let maps = ContextMaps(goals: [1: trip.id, 2: car.id], debts: [1: anna.id, 2: mike.id], assets: [1: flat.id, 2: house.id])
        let moved: (DraftFields, DraftPayload) -> (draft: DraftPayload?, deletion: DeletionCard?) = { record, old in
            let cards = corrected(record, of: [old], maps: maps, in: snapshot).cards
            guard cards.count == 2, case .drafts(let card) = cards[0], case .deletion(let deletion) = cards[1] else { return (nil, nil) }
            return (card.drafts.first, deletion)
        }
        
        let deposit = moved(DraftFields(type: .goalDeposit, title: "Car", amount: "100", goal: 2), added(move.id, .goalDeposit))
        #expect(deposit.draft?.goalID == car.id)
        #expect(deposit.draft?.amount == 100)
        #expect(deposit.draft?.currency == "EUR")
        #expect(deposit.draft?.day == "2026-12-14")
        #expect(deposit.draft?.note == "Bonus")
        #expect(deposit.draft?.id != move.id)
        #expect(deposit.deletion?.type == .goalMove)
        #expect(deposit.deletion?.rows.map(\.ref) == [.goalMove(move.id)])
        
        let paid = moved(DraftFields(type: .repayment, amount: "50", debt: 2), added(repayment.id, .repayment))
        #expect(paid.draft?.debtID == mike.id)
        #expect(paid.deletion?.rows.map(\.ref) == [.repayment(repayment.id)])
        
        let earned = moved(DraftFields(type: .ledgerEntry, amount: "700", code: "rent", asset: 2, direction: "income"), added(entry.id, .ledgerEntry))
        #expect(earned.draft?.assetID == house.id)
        #expect(earned.deletion?.rows.map(\.ref) == [.ledgerEntry(entry.id)])
    }
    
    @Test func aSavedDepositHasNoNameToChange() {
        let trip = Goal(name: "Trip", currencyCode: "RUB")
        let move = GoalMove(goalID: trip.id, amount: 100, currencyCode: "RUB", day: Fixture.day(day))
        let snapshot = AssistantSnapshot.reading(today: today, goals: [trip], moves: [move])
        let record = DraftFields(type: .goalDeposit, title: "Trip", amount: "200", goal: 1)
        let output = corrected(record, of: [added(move.id, .goalDeposit)], maps: ContextMaps(goals: [1: trip.id]), in: snapshot)
        
        #expect(output.cards == [.change(ChangeCard(
            target: .goalMove(move.id),
            proposal: DraftPayload(id: move.id, type: .goalDeposit, amount: 200, currency: "RUB"),
            lines: [ChangeLine(field: .record(.amount), before: rubles(100), after: rubles(200))]
        ))])
    }
    
    @Test func aSavedRepaymentBecomesTheWholeDebt() {
        let anna = Debt(name: "Anna", amount: 300, currencyCode: "RUB")
        let payments = [50, 100].map { DebtPayment(debtID: anna.id, amount: $0, currencyCode: "RUB", day: Fixture.day(day)) }
        let snapshot = AssistantSnapshot.reading(today: today, debts: [anna], debtPayments: [anna.id: payments])
        let record = DraftFields(type: .repayment, amount: "all", debt: 1)
        let output = corrected(record, of: [added(payments[1].id, .repayment)], maps: ContextMaps(debts: [1: anna.id]), in: snapshot)
        
        #expect(output.cards == [.change(ChangeCard(
            target: .repayment(payments[1].id),
            proposal: DraftPayload(id: payments[1].id, type: .repayment, amount: 250),
            lines: [ChangeLine(field: .record(.amount), before: rubles(100), after: rubles(250))]
        ))])
    }
    
    @Test func aSavedRecordIsEditedWithOnlyWhatChanged() {
        let coffee = spend("Coffee", 5)
        let taxi = spend("Taxi", 10)
        let posted = [added(coffee.id, .spend), added(taxi.id, .spend)]
        let output = corrected(DraftFields(title: "taxi", amount: "15", date: day), of: posted, in: .reading(today: today, spends: [coffee, taxi]))
        
        #expect(output.cards == [.change(ChangeCard(
            target: .spend(taxi.id),
            proposal: DraftPayload(id: taxi.id, type: .spend, amount: 15, currency: "RUB"),
            lines: [ChangeLine(field: .record(.amount), before: rubles(10), after: rubles(15))]
        ))])
        #expect(output.replacedID == nil)
    }
    
    @Test func aSavedDebtMovesToTheOtherSide() {
        let anna = Debt(name: "Anna", category: .personal, amount: 300, currencyCode: "RUB")
        let record = DraftFields(type: .debt, title: "Anna", amount: "300", code: "personal", direction: "lent")
        let output = corrected(record, of: [added(anna.id, .debt)], in: .reading(today: today, debts: [anna]))
        
        #expect(output.cards == [.change(ChangeCard(
            target: .debt(anna.id),
            proposal: DraftPayload(id: anna.id, type: .debt, direction: .lent),
            lines: [ChangeLine(field: .record(.direction), before: .text("borrowed"), after: .text("lent"))]
        ))])
    }
    
    @Test func aSavedRecordOfAnotherTypeIsOfferedForDeletionNextToTheNewOne() throws {
        let coffee = spend("Coffee", 5)
        let bonus = spend("Bonus", 100)
        let posted = [added(coffee.id, .spend), added(bonus.id, .spend)]
        let record = DraftFields(type: .income, title: "Bonus", amount: "100", date: day)
        let output = corrected(record, of: posted, in: .reading(today: today, spends: [coffee, bonus]))
        
        #expect(output.cards.count == 2)
        guard case .drafts(let card)? = output.cards.first, case .deletion(let deletion)? = output.cards.last else {
            Issue.record("A new draft comes with the wrong record")
            return
        }
        let new = try #require(card.drafts.first)
        #expect(card.drafts.count == 1)
        #expect(new.type == .income)
        #expect(new.amount == 100)
        #expect(!new.done)
        #expect(deletion.type == .spend)
        #expect(deletion.rows == [WriteTarget(ref: .spend(bonus.id), words: "Bonus 100 RUB 2026-12-15", name: "Bonus")])
        #expect(output.replacedID == nil)
    }
    
    @Test func aSavedRecordIsFoundByItsNameBeforeADraftOfTheNewType() throws {
        let coffee = spend("Coffee", 5)
        let refund = DraftPayload(id: UUID(), type: .income, title: "Refund", amount: 20, currency: "RUB", day: day)
        let record = DraftFields(type: .income, title: "Coffee", amount: "5", date: day)
        let output = corrected(record, of: [added(coffee.id, .spend), refund], in: .reading(today: today, spends: [coffee]))
        
        guard output.cards.count == 2, case .drafts(let card) = output.cards[0], case .deletion(let deletion) = output.cards[1] else {
            Issue.record("A new draft comes with the wrong record")
            return
        }
        #expect(card.drafts.map(\.type) == [.income])
        #expect(card.drafts.map(\.title) == ["Coffee"])
        #expect(deletion.rows.map(\.ref) == [.spend(coffee.id)])
        #expect(output.replacedID == nil)
    }
    
    @Test func aRecordDeletedSinceIsAddedAnew() throws {
        let gone = added(UUID(), .spend)
        let output = corrected(DraftFields(title: "Taxi", amount: "15"), of: [gone])
        let income = corrected(DraftFields(type: .income, title: "Taxi", amount: "15"), of: [gone])
        
        #expect(try #require(shown(in: output)).allSatisfy { $0.id != gone.id && !$0.done })
        #expect(output.replacedID == nil)
        #expect(try #require(shown(in: income)).map(\.type) == [.income])
    }
    
    @Test func aPlainAddLeavesTheLastCardAlone() throws {
        let snapshot = posting([draft("Taxi", 10)], in: .reading(today: today))
        let op = AssistantOp(kind: .add, records: [DraftFields(title: "Bolt", amount: "15")])
        let output = AddTool().run(op, maps: ContextMaps(), snapshot: snapshot)
        
        #expect(try #require(shown(in: output)).map(\.title) == ["Bolt"])
        #expect(output.replacedID == nil)
    }
    
    // MARK: - Undo
    
    @Test func anItemJustAddedIsDeletedByItsFirstDay() {
        let netflix = Fixture.payment(name: "Netflix", first: day)
        let gym = Fixture.payment(name: "Gym", first: day)
        let salary = Fixture.plan("Salary", first: day)
        let known = AssistantSnapshot.reading(today: today, payments: [netflix, gym], plans: [salary])
        let undo: (String, [String], Bool) -> AssistantOp = { type, words, isAll in
            AssistantOp(kind: .delete, type: type, pick: isAll ? .none : .newest, all: isAll, words: words, date: day)
        }
        let posted = posting([added(netflix.id, .subscription), added(gym.id, .subscription), added(salary.id, .regularIncome)], in: known)
        
        #expect(deleted(undo("subscription", ["Netflix"], false), in: posted)?.rows.map(\.ref) == [.payment(netflix.id)])
        #expect(deleted(undo("regular_income", ["Salary"], false), in: posted)?.rows.map(\.ref) == [.plan(salary.id)])
        #expect(deleted(undo("subscription", ["Netflix", "Gym"], true), in: posted)?.rows.count == 2)
        #expect(deleted(undo("subscription", ["Netflix", "Gym"], true), in: posted)?.isBulk == true)
        #expect(deleted(undo("subscription", ["Netflix"], false), in: known) == nil)
        #expect(deleted(undo("regular_income", ["Salary"], false), in: known)?.rows.isEmpty == true)
    }
    
    @Test func aChildRecordIsFoundByTheNameOfItsParent() {
        let mike = Debt(name: "Mike", amount: 300, currencyCode: "RUB")
        let loan = Debt(name: "Loan", amount: 300, currencyCode: "RUB")
        let trip = Goal(name: "Trip", currencyCode: "RUB")
        let flat = Asset(name: "Flat", currencyCode: "RUB")
        let repayments = [mike, loan].map { DebtPayment(debtID: $0.id, amount: 50, currencyCode: "RUB", day: Fixture.day(day)) }
        let move = GoalMove(goalID: trip.id, amount: 100, currencyCode: "RUB", day: Fixture.day(day))
        let entry = Fixture.entry(.income, 700, on: day, assetID: flat.id)
        let snapshot = AssistantSnapshot.reading(
            today: today,
            goals: [trip],
            moves: [move],
            debts: [mike, loan],
            debtPayments: Dictionary(grouping: repayments, by: \.debtID),
            assets: [flat],
            entries: [flat.id: [entry]]
        )
        let undo: (String, String) -> [TargetRef]? = { type, word in
            deleted(AssistantOp(kind: .delete, type: type, pick: .newest, words: [word], date: day), in: snapshot)?.rows.map(\.ref)
        }
        
        #expect(undo("repayment", "Mike") == [.repayment(repayments[0].id)])
        #expect(undo("goal_move", "Trip") == [.goalMove(move.id)])
        #expect(undo("ledger_entry", "Flat") == [.ledgerEntry(entry.id)])
        #expect(undo("repayment", "Trip") == [])
    }
    
    // MARK: - Helpers
    
    private func draft(_ title: String, _ amount: Decimal) -> DraftPayload {
        DraftPayload(id: UUID(), type: .spend, title: title, amount: amount, currency: "RUB", day: day)
    }
    
    private func added(_ id: UUID, _ type: DraftType) -> DraftPayload {
        DraftPayload(id: id, type: type).markedDone
    }
    
    private func spend(_ note: String, _ amount: Decimal) -> Spend {
        Spend(amount: amount, currencyCode: "RUB", day: Fixture.day(day), note: note, createdAt: today)
    }
    
    private func rubles(_ amount: Decimal) -> FactValue {
        .money(MoneyValue(amount: amount, code: "RUB"))
    }
    
    private func posting(_ drafts: [DraftPayload], after earlier: [DraftPayload] = [], in snapshot: AssistantSnapshot) -> AssistantSnapshot {
        var snapshot = snapshot
        snapshot.postedDrafts = [PostedDrafts(messageID: messageID, drafts: drafts), PostedDrafts(messageID: UUID(), drafts: earlier)]
        snapshot.chatDrafts = drafts + earlier
        return snapshot
    }
    
    private func corrected(
        _ record: DraftFields,
        of drafts: [DraftPayload],
        maps: ContextMaps = ContextMaps(),
        in snapshot: AssistantSnapshot = .reading(today: Fixture.moment("2026-12-15", 15))
    ) -> ToolOutput {
        replaced(record, maps: maps, in: posting(drafts, in: snapshot))
    }
    
    private func replaced(_ record: DraftFields, maps: ContextMaps = ContextMaps(), in snapshot: AssistantSnapshot) -> ToolOutput {
        AddTool().run(AssistantOp(kind: .add, replace: true, records: [record]), maps: maps, snapshot: snapshot)
    }
    
    private func shown(in output: ToolOutput) -> [DraftPayload]? {
        guard output.cards.count == 1, case .drafts(let card) = output.cards[0] else { return nil }
        return card.drafts
    }
    
    private func deleted(_ op: AssistantOp, in snapshot: AssistantSnapshot) -> DeletionCard? {
        guard case .deletion(let card)? = DeleteTool().run(op, maps: ContextMaps(), snapshot: snapshot).cards.first else { return nil }
        return card
    }
}
