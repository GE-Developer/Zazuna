//
//  ImportRejectedFile.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ImportRejectedFile: Error, Identifiable, Sendable, Equatable {
    let id = UUID()
    let name: String
    let error: ImportFileError
}
