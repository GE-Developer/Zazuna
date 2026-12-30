//
//  ChangeLineItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ChangeLineItem: Identifiable, Equatable {
    var text: String {
        "\(title) \(after)"
    }
    
    var spokenText: String {
        before.map { "\(title) \($0) → \(after)" } ?? text
    }
    
    let id: Int
    let title: String
    let before: String?
    let after: String
}
