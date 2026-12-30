//
//  AIAlert.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AIAlert: Identifiable, Equatable {
    enum Action: Equatable {
        case none
        case retry
        case settings
        case ultra
        case update
    }
    
    let id = UUID()
    let title: String
    let message: String
    let action: Action
    let feedback: Haptic
    
    init(title: String, message: String, action: Action, feedback: Haptic = .error) {
        self.title = title
        self.message = message
        self.action = action
        self.feedback = feedback
    }
}
