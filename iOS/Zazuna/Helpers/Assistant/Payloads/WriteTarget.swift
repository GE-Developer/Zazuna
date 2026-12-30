//
//  WriteTarget.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct WriteTarget: Codable, Sendable, Equatable {
    var ref: TargetRef
    var createID: UUID?
    var isAlready = false
    var effect: FactValue?
    var words: String?
    var name: String?
    var done = false
    
    var createdRef: TargetRef? {
        guard let createID else { return nil }
        return switch ref {
        case .spend: .spend(createID)
        case .income: .income(createID)
        case .ledgerEntry: .ledgerEntry(createID)
        case .balanceRecord: .balanceRecord(createID)
        default: nil
        }
    }
    
    var markedDone: WriteTarget {
        WriteTarget(ref: ref, createID: createID, words: words, name: name, done: true)
    }
}
