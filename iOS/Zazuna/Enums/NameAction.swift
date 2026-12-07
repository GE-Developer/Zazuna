//
//  NameAction.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum NameAction {
    case add
    case change
    
    init(name: String?) {
        self = name == nil ? .add : .change
    }
    
    @MainActor
    var title: String {
        switch self {
        case .add: L10n("Account.addName")
        case .change: L10n("Account.changeName")
        }
    }
}
