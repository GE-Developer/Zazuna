//
//  SyncRefused.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SyncRefused: Error {
    let code: String?
    let details: String
}
