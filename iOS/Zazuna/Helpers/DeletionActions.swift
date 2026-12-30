//
//  DeletionActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
protocol DeletionActions: AnyObject {
    associatedtype Item
    
    var changes: ChangeRunner { get }
    var deletion: DeleteRequest<Item> { get }
    
    func deleteMessage(for item: Item) -> String
    
    @discardableResult
    func delete(_ item: Item) -> Bool
}

extension DeletionActions {
    func requestDelete(_ item: Item) {
        deletion.request(item)
    }
}
