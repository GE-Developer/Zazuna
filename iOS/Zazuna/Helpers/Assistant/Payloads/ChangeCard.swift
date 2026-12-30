//
//  ChangeCard.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ChangeCard: Codable, Sendable, Equatable {
    var target: TargetRef?
    var proposal: DraftPayload?
    var setting: SettingKey?
    var value = ""
    var lines: [ChangeLine] = []
    var done = false
    
    var markedDone: ChangeCard {
        ChangeCard(target: target, setting: setting, done: true)
    }
}
