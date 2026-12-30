//
//  OpenAIProblem.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum OpenAIProblem: String, Decodable, Sendable {
    case noKey = "no_key"
    case keyRejected = "key_rejected"
    case unavailable
}
