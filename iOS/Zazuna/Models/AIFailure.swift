//
//  AIFailure.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AIFailure: Error, Sendable, Equatable {
    var code: AIFailureCode
    var retryAfter: Int?
    var resetsAt: Date?
    var moneyResetsAt: Date?
    var plan: String?
    var affordablePages: Int?
    
    init(_ code: AIFailureCode, retryAfter: Int? = nil, resetsAt: Date? = nil, moneyResetsAt: Date? = nil, plan: String? = nil, affordablePages: Int? = nil) {
        self.code = code
        self.retryAfter = retryAfter
        self.resetsAt = resetsAt
        self.moneyResetsAt = moneyResetsAt
        self.plan = plan
        self.affordablePages = affordablePages
    }
}
