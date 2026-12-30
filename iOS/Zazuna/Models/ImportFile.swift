//
//  ImportFile.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ImportFile: Identifiable, Sendable {
    enum Kind: String, Sendable {
        case table
        case pdf
        case images
        case text
    }
    
    enum Content: Sendable {
        case tables([ImportTable])
        case pdf(pages: [ImportPDFPage], data: Data)
        case images([Data])
        case text(String)
    }
    
    let id: UUID
    let name: String
    let kind: Kind
    let hash: String
    let content: Content
    
    init(id: UUID = UUID(), name: String, kind: Kind, hash: String, content: Content) {
        self.id = id
        self.name = name
        self.kind = kind
        self.hash = hash
        self.content = content
    }
}
