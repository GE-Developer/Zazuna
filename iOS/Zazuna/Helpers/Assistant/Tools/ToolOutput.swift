//
//  ToolOutput.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ToolOutput: Sendable, Equatable {
    var cards: [AssistantPayload] = []
    var section: ResultSection?
    var isEmpty = false
    var leftOut = 0
    var replacedID: UUID?
}
