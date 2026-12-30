//
//  AIRequest.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AIRequest: Encodable, Sendable {
    let v: Int
    let task: String
    let callID: String
    let parentID: String?
    let pages: Int?
    let context: AIContext
    let input: AIInput
    
    enum CodingKeys: String, CodingKey {
        case v
        case task
        case callID = "call_id"
        case parentID = "parent_id"
        case pages
        case context
        case input
    }
    
    init(v: Int, task: String, callID: String, parentID: String? = nil, pages: Int? = nil, context: AIContext, input: AIInput) {
        self.v = v
        self.task = task
        self.callID = callID
        self.parentID = parentID
        self.pages = pages
        self.context = context
        self.input = input
    }
    
    func withNewCallID() -> AIRequest {
        AIRequest(v: v, task: task, callID: UUID().uuidString.lowercased(), parentID: parentID, pages: pages, context: context, input: input)
    }
}
