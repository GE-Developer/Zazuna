//
//  PersonName.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct PersonName: Codable, Hashable, Sendable {
    let given: String?
    let family: String?
    
    var isEmpty: Bool {
        (given ?? "").isEmpty && (family ?? "").isEmpty
    }
}
