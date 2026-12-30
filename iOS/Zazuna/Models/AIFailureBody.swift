//
//  AIFailureBody.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AIFailureBody: Decodable, Sendable {
    let code: String?
    let retryAfter: Int?
    let resetsAt: Date?
    let moneyResetsAt: Date?
    let plan: String?
    let affordablePages: Int?
    
    enum CodingKeys: String, CodingKey {
        case code
        case retryAfter = "retry_after"
        case resetsAt = "resets_at"
        case moneyResetsAt = "money_resets_at"
        case plan
        case affordablePages = "affordable_pages"
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        code = try? container.decodeIfPresent(String.self, forKey: .code)
        retryAfter = try? container.decodeIfPresent(Int.self, forKey: .retryAfter)
        resetsAt = try? container.decodeIfPresent(Date.self, forKey: .resetsAt)
        moneyResetsAt = try? container.decodeIfPresent(Date.self, forKey: .moneyResetsAt)
        plan = try? container.decodeIfPresent(String.self, forKey: .plan)
        affordablePages = try? container.decodeIfPresent(Int.self, forKey: .affordablePages)
    }
    
    func failure(status: Int) -> AIFailure {
        let known = code.flatMap { AIFailureCode(rawValue: $0) }
        return AIFailure(known ?? Self.fallback(status: status), retryAfter: retryAfter, resetsAt: resetsAt, moneyResetsAt: moneyResetsAt, plan: plan, affordablePages: affordablePages)
    }
    
    static func fallback(status: Int) -> AIFailureCode {
        switch status {
        case 401: .unauthorized
        case 402: .noPlan
        case 403: .denied
        case 413: .tooLarge
        case 426: .updateRequired
        case 429: .rate
        case 500...599: .server
        default: .unknown
        }
    }
}
