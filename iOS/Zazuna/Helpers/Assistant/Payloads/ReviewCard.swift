//
//  ReviewCard.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ReviewCard: Sendable, Equatable {
    var edition = 0
    var month: String
    var day: String
    var baseCode: String
    var months: [ReviewMonth] = []
}

extension ReviewCard: Codable {
    private enum CodingKeys: String, CodingKey {
        case edition
        case month
        case day
        case baseCode
        case months
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        edition = try container.decodeIfPresent(Int.self, forKey: .edition) ?? 0
        month = try container.decodeIfPresent(String.self, forKey: .month) ?? ""
        day = try container.decodeIfPresent(String.self, forKey: .day) ?? ""
        baseCode = try container.decodeIfPresent(String.self, forKey: .baseCode) ?? ""
        months = try container.decodeIfPresent([ReviewMonth].self, forKey: .months) ?? []
    }
}
