//
//  AIUse.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AIUse: CaseIterable, Identifiable {
    case assistant
    case receipt
    case imports
    
    var id: Self { self }
    
    @MainActor
    var title: String {
        switch self {
        case .assistant: L10n("Assistant.title")
        case .receipt: L10n("Receipt.scan")
        case .imports: L10n("Import.title")
        }
    }
    
    @MainActor
    var message: String {
        switch self {
        case .assistant: L10n("AI.consent.assistant")
        case .receipt: L10n("AI.consent.receipt")
        case .imports: L10n("AI.consent.import")
        }
    }
}
