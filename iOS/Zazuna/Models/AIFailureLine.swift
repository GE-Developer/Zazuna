//
//  AIFailureLine.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct AIFailureLine: Equatable {
    let title: String
    let message: String
    let action: AIAlert.Action
    let feedback: Haptic
    let isRetryable: Bool
    
    init(title: String, message: String, action: AIAlert.Action = .none, feedback: Haptic = .error, isRetryable: Bool = true) {
        self.title = title
        self.message = message
        self.action = action
        self.feedback = feedback
        self.isRetryable = isRetryable
    }
}
