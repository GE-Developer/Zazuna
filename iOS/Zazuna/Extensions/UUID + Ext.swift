//
//  UUID + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CryptoKit
import Foundation

extension UUID {
    private static let namespace: [UInt8] = [
        0x5B, 0x2E, 0x6A, 0x9C, 0x3F, 0x14, 0x4E, 0x2B,
        0x9C, 0x0D, 0x7A, 0x1E, 0x5F, 0x8B, 0x2D, 0x47
    ]
    
    static func stable(_ name: String) -> UUID {
        var bytes = Array(Insecure.SHA1.hash(data: namespace + Array(name.utf8)).prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x50
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }
    
    static func preset(_ preset: DefaultCategory, kind: CategoryKind) -> UUID {
        stable("category/\(kind.rawValue)/\(preset.rawValue)")
    }
    
    static func imported(file: String, row: String) -> UUID {
        stable("import/\(file)/\(row)")
    }
    
    static func importedAgain(_ id: UUID) -> UUID {
        stable("import-again/\(id.uuidString.lowercased())")
    }
    
    static func receipt(plan: UUID, day: String) -> UUID {
        stable("receipt/\(plan.uuidString.lowercased())/\(day)")
    }
    
    static func charge(payment: UUID, day: String) -> UUID {
        stable("charge/\(payment.uuidString.lowercased())/\(day)")
    }
    
    static func incomePart(income: UUID, goal: UUID) -> UUID {
        stable("income-goal/\(income.uuidString.lowercased())/\(goal.uuidString.lowercased())")
    }
    
    static func shift(of item: UUID, after record: UUID) -> UUID {
        stable("shift/\(item.uuidString.lowercased())/\(record.uuidString.lowercased())")
    }
}
