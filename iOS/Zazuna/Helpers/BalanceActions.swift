//
//  BalanceActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class BalanceActions: DeletionActions {
    let changes: ChangeRunner
    let deletion = DeleteRequest<BalanceRecord>()
    
    private let store = BalanceStore.shared
    
    init(changes: ChangeRunner = ChangeRunner()) {
        self.changes = changes
    }
    
    func deleteMessage(for record: BalanceRecord) -> String {
        store.isStart(record) ? L10n("Balance.Delete.start") : L10n("Balance.Delete.adjustment")
    }
    
    func save(_ record: BalanceRecord) -> Bool {
        changes.run(.success) { try store.save(record) }
    }
    
    @discardableResult
    func delete(_ record: BalanceRecord) -> Bool {
        changes.run { try store.delete(record) }
    }
}
