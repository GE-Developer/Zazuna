//
//  AssistantPoint.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct AssistantPoint: Sendable, Equatable {
    var kind: PointKind
    var title: String
    var text: String
}

extension AssistantPoint: Codable {
    private enum CodingKeys: String, CodingKey {
        case kind
        case title
        case text
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        kind = (try? container.decodeIfPresent(PointKind.self, forKey: .kind)) ?? .tip
        title = (try? container.decodeIfPresent(String.self, forKey: .title)) ?? ""
        text = (try? container.decodeIfPresent(String.self, forKey: .text)) ?? ""
    }
}
