//
//  ImportFileError.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum ImportFileError: Error, Sendable, Equatable {
    case unreadable
    case locked
    case empty
    case tooLarge
    case unsupported
}
