//
//  AskedCardFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct AskedCardFactory {
    struct Head {
        let title: String
        let total: MoneyStrings?
        var verdict: String?
        var notes: [String] = []
        var period: CardPeriodItem?
    }
    
    private var periods: CardPeriodFormatter {
        CardPeriodFormatter(locale: locale, calendar: calendar, now: now)
    }
    
    let locale: Locale
    let calendar: Calendar
    let now: Date
    let values: CardValueFormatter
    
    // MARK: - Head
    
    func head(of card: ShowCard) -> Head? {
        switch card.type {
        case .outlook: outlook(card)
        case .rate: rate(card)
        case .goals: moved(card, by: .putAside, title: L10n("Goals.split"))
        case .debts: moved(card, by: .paidBack, title: card.query.debtKind == .lent ? L10n("Assistant.repaidToMe") : L10n("Debts.repaid.column"))
        default: nil
        }
    }
    
    func upcomingPeriod(of card: ShowCard) -> CardPeriodItem? {
        guard card.type == .upcoming, let start = calendar.date(fromDay: card.query.from) ?? calendar.date(fromDay: card.day) else { return nil }
        
        let last = calendar.date(fromDay: card.query.to) ?? calendar.date(byAdding: .day, value: max(card.query.days, 1) - 1, to: start)
        return last.map { CardPeriodItem(title: periods.text(from: start, to: $0)) }
    }
    
    private func outlook(_ card: ShowCard) -> Head? {
        guard let until = card.day(of: .until).flatMap({ calendar.date(fromDay: $0) }), let today = calendar.date(fromDay: card.day) else { return nil }
        
        let start = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        let period = CardPeriodItem(title: periods.text(from: min(start, until), to: until))
        if let asked = card.money(.asked), let after = card.money(.afterAsked) {
            return Head(
                title: String(format: L10n("Assistant.lowestAfter"), values.strings(asked).full),
                total: values.strings(after),
                verdict: verdict(of: card),
                period: period
            )
        }
        
        guard let lowest = card.money(.lowest) else {
            return Head(title: CostMode.stillToPay.title, total: card.money(.payments).map { values.strings($0) }, period: period)
        }
        let lowestDay = card.day(of: .lowestDay).map { values.text(.day($0)) }
        let usual = card.money(.usualLowest).map { String(format: L10n("Assistant.usualPace"), values.strings($0).full) }
        return Head(
            title: L10n("Assistant.lowest"),
            total: values.strings(lowest),
            verdict: card.money(.asked) == nil ? verdict(of: card) : nil,
            notes: [lowestDay, usual].compactMap(\.self),
            period: period
        )
    }
    
    private func verdict(of card: ShowCard) -> String? {
        let fit = card.figures.lazy.compactMap { figure -> OutlookFit? in
            guard figure.key == .fit || figure.key == .lasts, case .text(let text) = figure.value else { return nil }
            return OutlookFit(rawValue: text)
        }.first
        
        return switch fit {
        case .yes: L10n("Assistant.fits")
        case .onlyWithIncome: L10n("Assistant.onlyWithIncome")
        case .no: card.money(.shortBy).map { String(format: L10n("Assistant.shortBy"), values.strings($0).full) }
        case nil: nil
        }
    }
    
    private func rate(_ card: ShowCard) -> Head? {
        guard let asked = card.money(.asked), let converted = card.money(.converted) else { return nil }
        
        let updated = card.day(of: .ratesDay).map { String(format: L10n("Assistant.asOf"), values.text(.day($0))) }
        return Head(title: values.strings(asked).full, total: values.strings(converted), notes: [updated].compactMap(\.self))
    }
    
    private func moved(_ card: ShowCard, by key: CardFigureKey, title: String) -> Head? {
        guard
            let total = card.money(key),
            let from = calendar.date(fromDay: card.query.from),
            let to = calendar.date(fromDay: card.query.to)
        else { return nil }
        
        let day = calendar.date(fromDay: card.day) ?? now
        return Head(title: title, total: values.strings(total), period: CardPeriodItem(title: periods.title(from: from, to: to, day: day)))
    }
    
    // MARK: - Figures
    
    func figure(_ figure: CardFigure, id: Int, in card: ShowCard) -> CardFigureItem? {
        let isPriced = card.money(.afterAsked) != nil
        
        return switch (figure.key, figure.value) {
        case (.takenOut, .money(let amount)):
            CardFigureItem(id: id, title: L10n("Goals.withdrawal"), amount: values.strings(amount))
        case (.askedPerMonth, .money(let amount)):
            CardFigureItem(id: id, title: "\(values.strings(amount).full) \(L10n("Ledger.trend.monthly"))", text: reached(in: card) ?? L10n("Assets.noRate"))
        case (.askedDay, .day):
            card.money(.needByAsked).map { need in
                CardFigureItem(id: id, title: values.text(figure.value), text: String(format: L10n("Goals.need"), values.strings(need).full))
            }
        case (.payments, .money(let amount)) where card.money(.lowest) != nil:
            CardFigureItem(id: id, title: L10n("Spends.payments"), amount: values.strings(amount))
        case (.incomes, .money(let amount)):
            CardFigureItem(id: id, title: L10n("Income.expected"), amount: values.strings(amount))
        case (.lowest, .money(let amount)) where isPriced:
            CardFigureItem(id: id, title: L10n("Assistant.lowest"), amount: values.strings(card.money(.usualLowest) ?? amount))
        case (.onDay, .money(let amount)) where !isPriced:
            card.day(of: .until).map { day in
                CardFigureItem(id: id, title: String(format: L10n("Assistant.balanceOn"), values.text(.day(day))), amount: values.strings(amount))
            }
        case (.perDay, .money(let amount)) where !isPriced && amount.amount > 0:
            CardFigureItem(id: id, title: L10n("Assistant.freePerDay"), amount: values.strings(amount))
        case (.asked, .money(let amount)) where card.type == .outlook && !isPriced && card.money(.lowest) != nil:
            CardFigureItem(id: id, title: values.strings(amount).full, text: L10n("Assets.noRate"))
        case (.balanceState, .text(let state)) where !card.isBalanceOff:
            CardFigureItem(id: id, title: L10n("Balance.title"), text: balanceText(of: state))
        case (.rate, .money(let rate)):
            unit(of: rate, in: card).map { CardFigureItem(id: id, title: values.strings($0).full, amount: values.strings(rate)) }
        default:
            nil
        }
    }
    
    private func balanceText(of state: String) -> String {
        switch state {
        case ShowOutlook.noRate: L10n("Assets.noRate")
        case ShowOutlook.notComputed: L10n("Assistant.notCalculated")
        default: L10n("Balance.empty.spoken")
        }
    }
    
    private func reached(in card: ShowCard) -> String? {
        let value = [CardFigureKey.reachedIn, .monthsNeeded].lazy.compactMap { key in card.figures.first { $0.key == key }?.value }.first
        return value.map { values.text($0) }
    }
    
    private func unit(of rate: MoneyValue, in card: ShowCard) -> MoneyValue? {
        guard let asked = card.money(.asked) else { return nil }
        guard rate.code == asked.code else { return asked.amount == 1 ? nil : MoneyValue(amount: 1, code: asked.code) }
        return MoneyValue(amount: 1, code: card.query.toCurrency)
    }
}
