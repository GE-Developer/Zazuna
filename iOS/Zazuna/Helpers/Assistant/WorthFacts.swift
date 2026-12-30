//
//  WorthFacts.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum WorthFacts {
    static func facts(of worth: Worth, code: String) -> [ResultFact] {
        [net(of: worth, code: code)] + cash(of: worth, code: code) + excluded(from: worth)
    }
    
    static func net(of worth: Worth, code: String) -> ResultFact {
        ResultFact(label: label(of: worth), value: AssistantResults.money(worth.net, code: code))
    }
    
    static func cash(of worth: Worth, code: String) -> [ResultFact] {
        guard let cash = worth.cash, cash.amount > 0 else { return [] }
        return [ResultFact(label: "cash and deposit assets, may already be in the balance", value: AssistantResults.money(cash.amount, code: code))]
    }
    
    static func excluded(from worth: Worth) -> [ResultFact] {
        guard worth.excludedCount > 0 else { return [] }
        return [ResultFact(label: "assets and debts without a rate, left out of the net worth", value: .count(worth.excludedCount))]
    }
    
    private static func label(of worth: Worth) -> String {
        let debts = worth.borrowed.amount > 0 ? " minus debts the user owes" : ""
        guard worth.balance != nil else { return "net worth, assets\(debts), the balance is not counted" }
        guard worth.assets.amount > 0 else { return "net worth, the balance\(debts)" }
        return "net worth, assets\(worth.cash == nil ? "" : " without cash and deposits") plus the balance\(debts)"
    }
}
