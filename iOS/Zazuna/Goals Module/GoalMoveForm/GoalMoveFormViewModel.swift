//
//  GoalMoveFormViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class GoalMoveFormViewModel {
    var move: GoalMove
    var amount: AmountInput
    
    var kind: GoalMoveKind {
        get { move.kind }
        set { change(kind: newValue) }
    }
    
    var title: String {
        isNew ? move.kind.actionTitle : move.kind.title
    }
    
    var subtitle: String {
        goal.name
    }
    
    var hasChanges: Bool {
        move != initialMove || amount.hasChanges
    }
    
    var isDeleted: Bool {
        store.goal(id: move.goalID) == nil || (!isNew && moveStore.move(id: move.id) == nil)
    }
    
    var isDeposit: Bool {
        move.kind == .deposit
    }
    
    var previewItem: GoalItem {
        factory.item(for: goal, moves: otherMoves + [editedMove], today: AppDependencies.now)
    }
    
    var canSave: Bool {
        (amount.value ?? 0) > 0 && !isOverdrawn && !isUnpriced
    }
    
    var hint: String? {
        if !isDeposit, isUnpriced {
            return L10n("Assets.noRate")
        }
        if !isDeposit, isOverdrawn {
            return String(format: L10n("Goals.withdrawal.hint"), money.roundedStrings(available, code: goal.currencyCode).full)
        }
        return hints.amount
    }
    
    var today: Date {
        Calendar.zazuna.startOfDay(for: AppDependencies.now)
    }
    
    var kindTitle: String {
        L10n("Ledger.kind")
    }
    
    var deleteTitle: String {
        isDeposit ? L10n("Goals.deposit.delete") : L10n("Goals.withdrawal.delete")
    }
    
    private var goal: Goal {
        store.goal(id: move.goalID) ?? Goal(id: move.goalID, currencyCode: move.currencyCode)
    }
    
    private var otherMoves: [GoalMove] {
        moveStore.moves(of: move.goalID).filter { $0.id != move.id }
    }
    
    private var available: Decimal {
        calculator.balance(of: otherMoves, code: goal.currencyCode, exchange: currency.exchange).saved
    }
    
    private var isUnpriced: Bool {
        move.kind == .withdrawal && calculator.amount(of: editedMove, in: goal.currencyCode, exchange: currency.exchange) == nil
    }
    
    private var isOverdrawn: Bool {
        guard move.kind == .withdrawal, let amount = calculator.amount(of: editedMove, in: goal.currencyCode, exchange: currency.exchange) else {
            return false
        }
        
        return amount > available
    }
    
    private var editedMove: GoalMove {
        calculator.edited(move, amount: amount.value, from: initialMove, goalCode: goal.currencyCode, exchange: currency.exchange)
    }
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    let actions = GoalMoveActions()
    let titles = CommonTitles()
    let isNew: Bool
    let hints: AIMarkHints
    
    private let initialMove: GoalMove
    private let store = GoalStore.shared
    private let moveStore = GoalMoveStore.shared
    private let currency = CurrencyManager.shared
    private let haptics = HapticsManager.shared
    private let factory = GoalItemFactory()
    private let calculator = GoalCalculator()
    
    init(move: GoalMove, original: GoalMove? = nil, marks: Set<AIField> = []) {
        self.move = move
        hints = AIMarkHints(marks: marks)
        initialMove = original ?? move
        isNew = GoalMoveStore.shared.move(id: move.id) == nil
        amount = AmountInput(move.amount > 0 ? move.amount : nil)
    }
    
    func kindLabel(_ kind: GoalMoveKind) -> String {
        "\(kind == .deposit ? "+" : "\u{2212}") \(kind.title)"
    }
    
    func requestDelete() {
        actions.requestDelete(initialMove)
    }
    
    func save() -> Bool {
        canSave && actions.save(editedMove)
    }
    
    private func change(kind: GoalMoveKind) {
        guard kind != move.kind else { return }
        
        move.kind = kind
        haptics.play(.selection)
    }
}
