//
//  AssistantWords.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct AssistantWords: Sendable {
    var text: String
    var points: [AssistantPoint]
}

extension AssistantWords: Decodable {
    private enum CodingKeys: String, CodingKey {
        case text
        case points
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        text = (try? container.decodeIfPresent(String.self, forKey: .text)) ?? ""
        points = ((try? container.decodeIfPresent([Lossy<AssistantPoint>].self, forKey: .points)) ?? []).compactMap(\.value)
    }
}
