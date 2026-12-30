//
//  ImportPart.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ImportPart: Identifiable, Sendable, Equatable {
    enum Image: Sendable, Equatable {
        case photo(Int)
        case pdfPage(Int)
    }
    
    var callID: String {
        id.uuidString.lowercased()
    }
    
    let id: UUID
    let file: Int
    let pages: Int
    let text: String
    let images: [Image]
    let rows: Set<Int>
    let expected: Int
    let overlapsPrevious: Bool
    let span: ClosedRange<Int>
}
