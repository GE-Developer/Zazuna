//
//  CSVFile.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreTransferable
import Foundation

struct CSVFile: Transferable, Sendable {
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { file in
            Data(try await file.text().utf8)
        }
        .suggestedFileName { $0.name }
    }
    
    let name: String
    
    private let make: @Sendable () async throws -> String
    
    init(name: String, text: String) {
        self.init(name: name) { text }
    }
    
    init(name: String, make: @escaping @Sendable () async throws -> String) {
        self.name = name
        self.make = make
    }
    
    func text() async throws -> String {
        try await make()
    }
}
