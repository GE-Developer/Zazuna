//
//  TurnFailureFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct TurnFailureFactory {
    private var retry: String? {
        isBusy ? nil : titles.retry
    }
    
    let isPremium: Bool
    let canPurchase: Bool
    let canPost: Bool
    let isBusy: Bool
    let status: AIStatusText
    
    private let titles = CommonTitles()
    
    func items(for turns: [AssistantTurnRecord], in messages: [AssistantMessage]) -> [UUID: TurnFailureItem] {
        let records = Dictionary(turns.map { ($0.id, $0) }) { first, _ in first }
        let editions = Dictionary(messages.compactMap { message in message.payload.edition.map { (message.id, $0) } }) { first, _ in first }
        let shown = messages.filter { $0.payload.isShown }
        let questions = shown.indices.filter { shown[$0].payload.isQuestion }
        var items: [UUID: TurnFailureItem] = [:]
        
        for (number, index) in questions.enumerated() {
            let isLatest = number == questions.count - 1
            guard let record = records[shown[index].id], let item = item(for: record, isLatest: isLatest, editions: editions) else { continue }
            
            let end = isLatest ? shown.count - 1 : questions[number + 1] - 1
            items[shown[end].id] = item
        }
        
        return items
    }
    
    private func item(for record: AssistantTurnRecord, isLatest: Bool, editions: [UUID: Int]) -> TurnFailureItem? {
        let code = record.state.failure
        let isStep = record.state.stepBody != nil
        let canRepeatStep = isLatest && code != .noParent && code != .parentLimit && AssistantFlow.acceptsWords(record.state.describes, current: editions)
        let stepAction = canRepeatStep ? retry : nil
        
        return switch record.phase {
        case .done:
            nil
        case .stopped where isStep, .notAnswered where isStep:
            line(record.id, title: L10n("Assistant.stopped"), action: stepAction, isQuiet: true)
        case .stepFailed, .stepping:
            line(record.id, title: L10n("Chat.noExplanation"), action: stepAction, isQuiet: true)
        case .stopped where isLatest:
            line(record.id, title: L10n("Assistant.stopped"), action: retry, isQuiet: true)
        case .planFailed where isLatest, .planning where isLatest, .searching where isLatest:
            planFailure(record.id, code: code)
        case .planFailed, .planning, .searching, .stopped, .notAnswered:
            line(record.id, title: L10n("Assistant.notAnswered"), isQuiet: true)
        }
    }
    
    private func planFailure(_ id: UUID, code: AIFailureCode?) -> TurnFailureItem {
        let title = L10n("Assistant.failed")
        
        switch code {
        case .noPlan where !isPremium:
            return line(id, title: title, reason: L10n("Trends.closed"), action: L10n("Assistant.getPremium"), opensPaywall: true)
        case nil, .limit, .attempts, .budget:
            return line(id, title: title, action: canPost ? retry : nil)
        case let code?:
            let failure = status.failure(AIFailure(code), canPurchase: canPurchase)
            return line(id, title: code == .noPlan ? failure.title : title, reason: failure.message, action: failure.isRetryable ? retry : nil)
        }
    }
    
    private func line(
        _ id: UUID,
        title: String,
        reason: String? = nil,
        action: String? = nil,
        opensPaywall: Bool = false,
        isQuiet: Bool = false
    ) -> TurnFailureItem {
        TurnFailureItem(questionID: id, title: title, reason: reason, actionTitle: action, opensPaywall: opensPaywall, isQuiet: isQuiet)
    }
}
