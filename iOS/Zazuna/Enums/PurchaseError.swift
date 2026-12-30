//
//  PurchaseError.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum PurchaseError: Error, Equatable, Sendable {
    case unavailable
    case network
    case notAllowed
    case otherAccount
    case alreadyOwned
    case unknown
}
