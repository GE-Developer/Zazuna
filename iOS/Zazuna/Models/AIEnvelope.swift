//
//  AIEnvelope.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AIEnvelope<Payload: Decodable & Sendable>: Decodable, Sendable {
    let callID: String?
    let attempt: Int?
    let result: Payload
    let quota: AIUsage?
    
    enum CodingKeys: String, CodingKey {
        case callID = "call_id"
        case attempt
        case result
        case quota
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        callID = try? container.decodeIfPresent(String.self, forKey: .callID)
        attempt = try? container.decodeIfPresent(Int.self, forKey: .attempt)
        result = try container.decode(Payload.self, forKey: .result)
        quota = try? container.decodeIfPresent(AIUsage.self, forKey: .quota)
    }
}
