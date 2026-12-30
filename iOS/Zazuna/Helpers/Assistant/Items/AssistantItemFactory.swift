//
//  AssistantItemFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct AssistantItemFactory {
    private let cards: CardItemFactory
    private let formatter: FactFormatter
    private let leadLimit = 120
    
    init(writer: CardWriter, locale: Locale, calendar: Calendar, now: Date, ops: @escaping @MainActor () -> CardOpFactory) {
        cards = CardItemFactory(writer: writer, locale: locale, calendar: calendar, now: now, ops: ops)
        formatter = FactFormatter(locale: locale, calendar: calendar)
    }
    
    func item(for message: AssistantMessage, describesReview: Bool) -> MessageItem? {
        switch message.payload {
        case .question(let question):
            .question(QuestionItem(id: message.id, text: question.text, label: String(format: L10n("Chat.asked"), question.text)))
        case .reply(let reply):
            .reply(self.reply(reply, id: message.id))
        case .answer(let answer):
            words(of: answer, id: message.id, describesReview: describesReview)
        case .notice:
            nil
        case .search, .review, .show, .drafts, .change, .action, .deletion, .link:
            cards.item(for: message).map { .card($0) }
        }
    }
    
    private func reply(_ line: AssistantReplyLine, id: UUID) -> ReplyItem {
        switch line.code {
        case .unclear: ReplyItem(id: id, text: L10n("Chat.unreadable.message"), showsStarters: true)
        case .partial: ReplyItem(id: id, text: line.leftOut.map { L10n("\($0) Assistant.notFit") } ?? L10n("Chat.partial.message"), showsStarters: false)
        }
    }
    
    private func words(of answer: AssistantAnswer, id: UUID, describesReview: Bool) -> MessageItem? {
        let paragraphs = answer.text.split(whereSeparator: \.isNewline)
            .map { segments(of: $0.trimmingCharacters(in: .whitespaces), in: answer) }
            .filter { !$0.isEmpty }
        let points = answer.points.enumerated().map { index, point in
            PointItem(id: index, kind: point.kind, title: segments(of: point.title, in: answer), text: segments(of: point.text, in: answer))
        }
        guard !paragraphs.isEmpty || !points.isEmpty else { return nil }
        
        let lead = plain(paragraphs)
        let text = plain(paragraphs + points.flatMap { [$0.title, $0.text] })
        let disclaimer = describesReview ? L10n("Assistant.disclaimer") : nil
        
        return .words(WordsItem(
            id: id,
            paragraphs: paragraphs,
            points: points,
            leads: !points.isEmpty && lead.count <= leadLimit,
            disclaimer: disclaimer,
            text: text,
            label: String(format: L10n("Assistant.says"), [text, disclaimer].compactMap(\.self).joined(separator: "\n"))
        ))
    }
    
    private func segments(of text: String, in answer: AssistantAnswer) -> [TokenSegment] {
        TokenText.segments(text, values: answer.values, formatter: formatter)
    }
    
    private func plain(_ parts: [[TokenSegment]]) -> String {
        parts.map { TokenText.plain($0) }.joined(separator: "\n")
    }
}
