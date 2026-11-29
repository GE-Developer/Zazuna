//
//  GoalMoveActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class GoalMoveActions {
    let changes = ChangeRunner()
    let deletion = DeleteRequest<GoalMove>()
    
    private let store = GoalMoveStore.shared
    private let router = AppRouter.shared
    
    func deleteMessage(for move: GoalMove) -> String {
        if move.incomeID != nil { return L10n("Goals.Delete.part") }
        return move.kind == .deposit ? L10n("Goals.Delete.deposit") : L10n("Goals.Delete.withdrawal")
    }
    
    func save(_ move: GoalMove) -> Bool {
        changes.run(.success) { try store.save(move) }
    }
    
    func edit(_ move: GoalMove) {
        router.editMove(move)
    }
    
    func requestDelete(_ move: GoalMove) {
        deletion.request(move)
    }
    
    func delete(_ move: GoalMove) {
        changes.run { try store.delete(move) }
    }
}
