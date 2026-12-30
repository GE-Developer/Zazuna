//
//  AssistantPlan.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct AssistantPlan: Sendable, Equatable {
    var ops: [AssistantOp] = []
    var text = ""
    var leftOut = 0
}

extension AssistantPlan: Codable {
    private enum CodingKeys: String, CodingKey {
        case ops
        case text
        case leftOut = "left_out"
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let planned = (try? container.decodeIfPresent([Lossy<AssistantOp>].self, forKey: .ops)) ?? []
        ops = planned.compactMap(\.value)
        text = (try? container.decodeIfPresent(String.self, forKey: .text)) ?? ""
        leftOut = max((try? container.decodeIfPresent(Int.self, forKey: .leftOut)) ?? 0, 0) + planned.count - ops.count
    }
}
