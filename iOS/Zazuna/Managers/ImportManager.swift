//
//  ImportManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class ImportManager {
    private(set) var session = ImportSession()
    
    static let shared = ImportManager()
    
    private init() {}
    
    func startOver() {
        session.stop()
        session = ImportSession()
    }
}
