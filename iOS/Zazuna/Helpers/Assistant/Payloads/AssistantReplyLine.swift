//
//  AssistantReplyLine.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct AssistantReplyLine: Codable, Sendable, Equatable {
    let code: AssistantReply
    let leftOut: Int?
    
    init(code: AssistantReply, leftOut: Int? = nil) {
        self.code = code
        self.leftOut = leftOut
    }
}
