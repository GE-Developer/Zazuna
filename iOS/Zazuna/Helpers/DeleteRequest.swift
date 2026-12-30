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
        titles.delete
    }
    
    var cancelTitle: String {
        titles.cancel
    }
    
    private(set) var item: Item?
    
    private let titles = CommonTitles()
    private let haptics = HapticsManager.shared
    
    func request(_ item: Item) {
        self.item = item
        haptics.play(.warning)
        isPresented = true
    }
}
