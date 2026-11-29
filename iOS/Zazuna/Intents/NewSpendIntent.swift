//
//  NewSpendIntent.swift
//  Zazuna
//
//  Created by GE-Developer
//

import AppIntents

struct NewSpendIntent: AppIntent {
    static let title: LocalizedStringResource = "Spends.new"
    static let openAppWhenRun = true
    static let isDiscoverable = false
    
    func perform() async throws -> some IntentResult {
        await open()
        return .result()
    }
}
