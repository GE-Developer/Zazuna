//
//  AIRetryPolicy.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AIRetryPolicy: Sendable, Equatable {
    enum Decision: Sendable, Equatable {
        case retry(after: Duration, refresh: Bool)
        case stop
    }
    
    let deadline: Duration
    let maxResends: Int
    let maxPolls: Int
    let pollInterval: Duration
    let backoff: Duration
    let resendWindow: Duration
    
    static let task = AIRetryPolicy(deadline: .seconds(60), maxResends: 1, maxPolls: 20, pollInterval: .seconds(3), backoff: .seconds(1), resendWindow: .seconds(20))
    static let importProbe = AIRetryPolicy(deadline: .seconds(100), maxResends: 1, maxPolls: 15, pollInterval: .seconds(5), backoff: .seconds(2), resendWindow: .seconds(30))
    static let importPart = AIRetryPolicy(deadline: .seconds(150), maxResends: 1, maxPolls: 25, pollInterval: .seconds(5), backoff: .seconds(2), resendWindow: .seconds(40))
    static let quota = AIRetryPolicy(deadline: .seconds(15), maxResends: 1, maxPolls: 0, pollInterval: .seconds(3), backoff: .seconds(1), resendWindow: .seconds(8))
    
    func next(after failure: AIFailure, resends: Int, polls: Int, refreshed: Bool, elapsed: Duration) -> Decision {
        switch failure.code {
        case .unauthorized:
            return refreshed ? .stop : .retry(after: .zero, refresh: true)
        case .inProgress:
            let suggested = failure.retryAfter.map { Duration.seconds(max($0, 1)) } ?? pollInterval
            let wait = min(suggested, pollInterval)
            guard polls < maxPolls, elapsed + wait < deadline else { return .stop }
            return .retry(after: wait, refresh: false)
        default:
            guard failure.code.isTransient, resends < maxResends, elapsed <= resendWindow, elapsed + backoff < deadline else { return .stop }
            return .retry(after: backoff, refresh: false)
        }
    }
}
