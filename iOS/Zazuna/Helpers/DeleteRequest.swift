//
//  DeleteRequest.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class DeleteRequest<Item> {
    var isPresented = false
    
    var title: String {
        L10n("Payments.Action.delete")
    }
    
    var cancelTitle: String {
        L10n("Payments.Action.cancel")
    }
    
    private(set) var item: Item?
    
    private let haptics = HapticsManager.shared
    
    func request(_ item: Item) {
        self.item = item
        haptics.notification(type: .warning)
        isPresented = true
    }
}
