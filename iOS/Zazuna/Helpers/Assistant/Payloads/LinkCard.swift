//
//  LinkCard.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct LinkCard: Codable, Sendable, Equatable {
    var screen: AssistantScreen?
    var target: TargetRef?
    var kind: CategoryKind?
}
