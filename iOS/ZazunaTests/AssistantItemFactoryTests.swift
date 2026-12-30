//
//  AssistantItemFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct AssistantItemFactoryTests {
    private var isolatedPrice: String {
        "\u{2068}" + FactFormatter(locale: LanguageManager.shared.locale, calendar: Fixture.calendar).string(price) + "\u{2069}"
    }
    
    private let price = FactValue.money(MoneyValue(amount: 15, code: "USD"))
    private let netflix = AssistantPoint(kind: .subscription, title: "Netflix costs more", text: "The new price is {f1}.")
    
    @Test func everyLineOfTheTextIsAParagraph() throws {
        let words = try #require(try words("Netflix costs {f1}. \n\n \n Cancel it."))
        let first = "Netflix costs \(isolatedPrice)."
        
        #expect(words.paragraphs.map { TokenText.plain($0) } == [first, "Cancel it."])
        #expect(words.text == first + "\nCancel it.")
        #expect(words.label == String(format: L10n("Assistant.says"), words.text))
        #expect(words.points.isEmpty)
    }
    
    @Test func onlyAShortTextLeadsItsPoints() throws {
        let short = String(repeating: "a", count: 120)
        
        #expect(try words(short, points: [netflix])?.leads == true)
        #expect(try words(short + "a", points: [netflix])?.leads == false)
        #expect(try words(short)?.leads == false)
    }
    
    @Test func pointsAreSpokenAfterTheText() throws {
        let words = try #require(try words("October was calm.", points: [netflix]))
        
        #expect(words.points.map(\.kind) == [.subscription])
        #expect(words.text == "October was calm.\nNetflix costs more\nThe new price is \(isolatedPrice).")
    }
    
    @Test func pointsWithoutATextAreAnAnswerAndNothingAtAllIsNot() throws {
        let points = try #require(try words("", points: [netflix]))
        
        #expect(points.paragraphs.isEmpty)
        #expect(points.text == "Netflix costs more\nThe new price is \(isolatedPrice).")
        #expect(try words(" \n ") == nil)
    }
    
    @Test func theDisclaimerStandsApartFromTheWordsOfAReview() throws {
        let words = try #require(try words("October was calm.", describesReview: true))
        
        #expect(words.disclaimer == L10n("Assistant.disclaimer"))
        #expect(words.text == "October was calm.")
    }
    
    @Test func theLinesOfTheAppAreShortAndOfferStartersOnlyWhenNothingWasUnderstood() throws {
        let unclear = try #require(try reply(.unclear))
        let partial = try #require(try reply(.partial))
        
        #expect(unclear.text == L10n("Chat.unreadable.message"))
        #expect(partial.text == L10n("Chat.partial.message"))
        #expect(try reply(.partial, leftOut: 3)?.text == L10n("\(3) Assistant.notFit"))
        #expect(unclear.showsStarters)
        #expect(!partial.showsStarters)
    }
    
    // MARK: - Helpers
    
    private func words(_ text: String, points: [AssistantPoint] = [], describesReview: Bool = false) throws -> WordsItem? {
        let usage = try Usage()
        let answer = AssistantAnswer(text: text, points: points, values: ["f1": price], describes: [])
        let message = AssistantMessage(id: UUID(), chatID: UUID(), order: 0, createdAt: Usage.now, payload: .answer(answer))
        let writer = usage.cardWriter()
        
        return usage.run {
            guard case .words(let words)? = factory(writer).item(for: message, describesReview: describesReview) else { return nil }
            return words
        }
    }
    
    private func reply(_ code: AssistantReply, leftOut: Int? = nil) throws -> ReplyItem? {
        let usage = try Usage()
        let message = AssistantMessage(id: UUID(), chatID: UUID(), order: 0, createdAt: Usage.now, payload: .reply(AssistantReplyLine(code: code, leftOut: leftOut)))
        let writer = usage.cardWriter()
        
        return usage.run {
            guard case .reply(let reply)? = factory(writer).item(for: message, describesReview: false) else { return nil }
            return reply
        }
    }
    
    private func factory(_ writer: CardWriter) -> AssistantItemFactory {
        AssistantItemFactory(writer: writer, locale: LanguageManager.shared.locale, calendar: Fixture.calendar, now: Usage.now) {
            CardOpFactory(calendar: Fixture.calendar, now: Usage.now)
        }
    }
}
