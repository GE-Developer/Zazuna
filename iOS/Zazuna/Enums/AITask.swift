//
//  AITask.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AITask: String, Sendable {
    case receipt
    case importProbe = "import_probe"
    case importPart = "import_part"
    case chat
    case chatAnswer = "chat_answer"
    
    @MainActor
    var readingTitle: String {
        switch self {
        case .receipt: L10n("AI.reading.receipt")
        case .importProbe: L10n("AI.reading.importProbe")
        case .importPart: L10n("AI.reading")
        case .chat, .chatAnswer: L10n("AI.reading.chat")
        }
    }
    
    @MainActor
    var failedTitle: String {
        switch self {
        case .chat, .chatAnswer: L10n("Chat.failed.title")
        default: L10n("AI.failed.title")
        }
    }
    
    @MainActor
    var unreadableMessage: String {
        switch self {
        case .receipt: L10n("Receipt.unreadable.message")
        case .importProbe, .importPart: L10n("Import.unreadable.message")
        case .chat, .chatAnswer: L10n("Chat.unreadable.message")
        }
    }
    
    @MainActor
    var tooLargeAlert: AIAlert {
        switch self {
        case .receipt: AIAlert(title: L10n("Receipt.photo.title"), message: L10n("Receipt.photo.message"), action: .none)
        case .importProbe, .importPart: AIAlert(title: L10n("AI.failed.title"), message: L10n("Import.tooLarge.message"), action: .none)
        case .chat, .chatAnswer: AIAlert(title: L10n("Chat.failed.title"), message: L10n("Chat.tooLong"), action: .none, feedback: .warning)
        }
    }
}
