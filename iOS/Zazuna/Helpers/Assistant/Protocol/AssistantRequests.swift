//
//  AssistantRequests.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AssistantRequests {
    static func plan(callID: String, context: AIContext, text: String, history: [AssistantHistoryItem], overview: String) -> AIRequest {
        AIRequest(
            v: AIClient.protocolVersion,
            task: AITask.chat.rawValue,
            callID: callID,
            context: context,
            input: AIInput(text: text, history: history.isEmpty ? nil : history, overview: overview.isEmpty ? nil : overview)
        )
    }
    
    static func step(
        callID: String,
        parentID: String,
        language: String,
        today: String,
        name: String?,
        block: String,
        history: [AssistantHistoryItem]
    ) -> AIRequest {
        var context = AIContext(language: language, today: today, categories: [])
        context.name = name
        return AIRequest(
            v: AIClient.protocolVersion,
            task: AITask.chatAnswer.rawValue,
            callID: callID,
            parentID: parentID,
            context: context,
            input: AIInput(text: block, history: history.isEmpty ? nil : history)
        )
    }
    
    static func withNewCallID(_ body: Data) -> Data? {
        guard var request = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return nil }
        request[AIRequest.CodingKeys.callID.rawValue] = UUID().uuidString.lowercased()
        return try? JSONSerialization.data(withJSONObject: request)
    }
}
