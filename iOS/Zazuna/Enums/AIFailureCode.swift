//
//  AIFailureCode.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AIFailureCode: String, Codable, Sendable {
    case badRequest = "bad_request"
    case updateRequired = "update_required"
    case tooLarge = "too_large"
    case unauthorized
    case denied
    case consentRequired = "consent_required"
    case noPlan = "no_plan"
    case conflict
    case inProgress = "in_progress"
    case alreadyDone = "already_done"
    case expired
    case rate
    case limit
    case attempts
    case budget
    case pageCeiling = "page_ceiling"
    case noParent = "no_parent"
    case parentLimit = "parent_limit"
    case aiOff = "ai_off"
    case busy
    case unavailable
    case aiBusy = "ai_busy"
    case aiUnavailable = "ai_unavailable"
    case aiTimeout = "ai_timeout"
    case aiFailed = "ai_failed"
    case unreadable
    case offline
    case timedOut = "timed_out"
    case server
    case cancelled
    case unknown
    
    var isTransient: Bool {
        switch self {
        case .busy, .unavailable, .aiBusy, .aiFailed, .offline, .server: true
        default: false
        }
    }
    
    var needsNewCallID: Bool {
        switch self {
        case .alreadyDone, .expired, .conflict: true
        default: false
        }
    }
    
    init(from decoder: any Decoder) throws {
        self = AIFailureCode(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .unknown
    }
}
