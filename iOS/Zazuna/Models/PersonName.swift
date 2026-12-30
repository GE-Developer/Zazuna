//
//  PersonName.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct PersonName: Codable, Hashable, Sendable {
    var isEmpty: Bool {
        (given ?? "").isEmpty && (family ?? "").isEmpty
    }
    
    let given: String?
    let family: String?
}
