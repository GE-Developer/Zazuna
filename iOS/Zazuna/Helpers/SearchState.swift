//
//  SearchState.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class SearchState {
    var text = ""
    var isPresented = false
    var isShown = false
    
    var query: String {
        text.trimmingCharacters(in: .whitespaces)
    }
    
    var hasQuery: Bool {
        !query.isEmpty
    }
    
    var isActive: Bool {
        isShown || isPresented || hasQuery
    }
    
    func show() {
        isShown = true
    }
    
    func reset() {
        text = ""
        isPresented = false
        isShown = false
    }
    
    func matches(_ fields: String...) -> Bool {
        matches(fields)
    }
    
    func matches(_ fields: [String]) -> Bool {
        !hasQuery || fields.contains { $0.localizedStandardContains(query) }
    }
    
    func end(then action: @escaping @MainActor () -> Void) {
        guard isPresented else {
            action()
            return
        }
        
        isPresented = false
        
        Task {
            try? await Task.sleep(for: Metrics.searchEndDelay)
            action()
        }
    }
}
