//
//  ServerGrant.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ServerGrant: Codable, Equatable, Sendable {
    static let none = ServerGrant(isPremium: false, isDeveloper: false, message: nil)
    
    let isPremium: Bool
    let isDeveloper: Bool
    let message: String?
    
    enum CodingKeys: String, CodingKey {
        case isPremium = "is_premium"
        case isDeveloper = "is_developer"
        case message
    }
}
