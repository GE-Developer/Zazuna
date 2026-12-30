//
//  PostedDrafts.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PostedDrafts: Sendable, Equatable {
    let messageID: UUID
    let drafts: [DraftPayload]
}
