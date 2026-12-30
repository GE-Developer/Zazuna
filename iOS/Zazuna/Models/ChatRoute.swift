//
//  ChatRoute.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ChatRoute: Identifiable, Hashable, Sendable {
    let id = UUID()
    let chatID: UUID?
}
