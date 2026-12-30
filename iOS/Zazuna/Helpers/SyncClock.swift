//
//  SyncClock.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SyncClock: Sendable {
    let tag: Int64
    
    private static let tagBits: Int64 = 16
    
    private let now: @Sendable () -> Date
    
    init(tag: Int64, now: @escaping @Sendable () -> Date = { AppDependencies.now }) {
        self.tag = tag & ((1 << Self.tagBits) - 1)
        self.now = now
    }
    
    init(installID: String?) {
        guard let installID, let id = UUID(uuidString: installID) else {
            self.init(tag: 0)
            return
        }
        
        self.init(tag: (Int64(id.uuid.0) << 8) | Int64(id.uuid.1))
    }
    
    func next(after last: Int64) -> Int64 {
        let millis = Int64((now().timeIntervalSince1970 * 1000).rounded(.down))
        let physical = (millis << Self.tagBits) | tag
        let logical = (((last >> Self.tagBits) + 1) << Self.tagBits) | tag
        return max(physical, logical)
    }
}
