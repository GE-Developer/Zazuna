//
//  OwnerItemFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct OwnerItemFactory {
    private let locale = Locale(identifier: "en_US")
    private let code = "USD"
    private let cent = Decimal(1) / 100
    private let wrapPoint = "\u{200B}"
    
    func item(for report: OwnerReport) -> OwnerReportItem {
        let people = report.people.sorted { $0.costUSD > $1.costUSD }
        let isCapped = report.peopleCount > people.count
        
        return OwnerReportItem(
            registered: number(report.peopleCount),
            subscribed: number(report.subscribedCount),
            cost: cost(report.costUSD),
            tokens: compact(report.tokens),
            openAI: item(for: report.openAI),
            people: people.enumerated().map { item(for: $1, place: $0 + 1) },
            footer: isCapped ? "The first \(number(people.count)) of \(number(report.peopleCount)) people" : nil
        )
    }
    
    func message(of failure: AIFailure) -> String {
        switch failure.code {
        case .denied: "Wrong password"
        case .attempts: failure.resetsAt.map { "Too many attempts. Try again after \(time($0))." } ?? "Too many attempts. Try again later."
        case .offline: "No connection. Try again."
        default: "The server didn't answer. Try again."
        }
    }
    
    func message(of problem: OpenAIProblem) -> String {
        switch problem {
        case .noKey: "Add OPENAI_ADMIN_KEY in Supabase Secrets"
        case .keyRejected: "OpenAI refused the admin key"
        case .unavailable: "OpenAI didn't answer"
        }
    }
    
    private func item(for person: OwnerPerson, place: Int) -> OwnerPersonItem {
        let email = breakable(person.email)
        let status = status(of: person)
        let hasUse = person.tokens > 0 || person.costUSD > 0
        let cost = hasUse ? cost(person.costUSD) : nil
        let tokens = hasUse ? "\(compact(person.tokens)) tokens" : nil
        let facts = [number(place), person.name, person.email, status, cost ?? "no AI use", tokens].compactMap(\.self)
        
        return OwnerPersonItem(
            id: person.id,
            place: number(place),
            title: person.name ?? email,
            subtitle: person.name == nil ? status : "\(email)\n\(status)",
            plan: person.plan,
            cost: cost.map { strings($0) },
            tokens: tokens,
            accessibilityLabel: facts.joined(separator: ", ")
        )
    }
    
    private func item(for money: OpenAIMoney) -> OpenAIMoneyItem {
        let canEnter = money.problem == nil || money.problem == .unavailable
        
        if money.isRefused {
            return OpenAIMoneyItem(value: strings("Out of credits"), isLow: true, subtitle: "OpenAI refused the last request", canEnter: canEnter)
        }
        if let problem = money.problem {
            return OpenAIMoneyItem(value: problem == .noKey ? nil : strings("—", spoken: "unknown"), subtitle: message(of: problem), canEnter: canEnter)
        }
        guard let balance = money.balanceUSD, let date = money.balanceAt, let spent = money.spentUSD else {
            return OpenAIMoneyItem(isInvitation: true, subtitle: "Enter the balance", canEnter: canEnter)
        }
        
        let left = dollars(max(balance - spent, 0))
        let isEmpty = spent >= balance
        
        return OpenAIMoneyItem(
            value: strings("≈ \(left)", spoken: "about \(left)"),
            isLow: isEmpty,
            subtitle: isEmpty ? "Topped up? Enter the new balance" : "\(dollars(balance)) on \(day(date)), \(dollars(spent)) spent since",
            canEnter: canEnter
        )
    }
    
    private func status(of person: OwnerPerson) -> String {
        switch person.plan {
        case .ultra: person.expiresAt.map { "Ultra until \(day($0))" } ?? "Ultra"
        case .premium: person.expiresAt.map { "Premium until \(day($0))" } ?? "Premium Lifetime"
        case .gift: "Gift"
        case nil: "Joined \(day(person.createdAt))"
        }
    }
    
    private func breakable(_ email: String) -> String {
        email.replacing("@", with: "@" + wrapPoint).replacing(".", with: "." + wrapPoint)
    }
    
    private func strings(_ text: String, spoken: String? = nil) -> MoneyStrings {
        MoneyStrings(spoken: spoken, full: text, rounded: text, compact: text)
    }
    
    private func cost(_ amount: Decimal) -> String {
        amount > 0 && amount < cent ? "<\(dollars(cent))" : dollars(amount)
    }
    
    private func dollars(_ amount: Decimal) -> String {
        MoneyFormatter(locale: locale).string(amount, code: code)
    }
    
    private func number(_ value: Int) -> String {
        value.formatted(.number.locale(locale))
    }
    
    private func compact(_ value: Int) -> String {
        value.formatted(.number.notation(.compactName).locale(locale))
    }
    
    private func day(_ date: Date) -> String {
        DayFormatter(locale: locale).string(date)
    }
    
    private func time(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale))
    }
}
