//
//  DeepLink.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum DeepLink: Hashable {
    case payment(UUID)
    case payments
    case premium
    case spend
    case spends
    
    var url: URL? {
        switch self {
        case .payment(let id): URL(string: "\(Self.scheme)://\(Self.paymentHost)/\(id.uuidString)")
        case .payments: URL(string: "\(Self.scheme)://\(Self.paymentsHost)")
        case .premium: URL(string: "\(Self.scheme)://\(Self.premiumHost)")
        case .spend: URL(string: "\(Self.scheme)://\(Self.spendHost)")
        case .spends: URL(string: "\(Self.scheme)://\(Self.spendsHost)")
        }
    }
    
    private static let scheme = "zazuna"
    private static let paymentHost = "payment"
    private static let paymentsHost = "payments"
    private static let premiumHost = "premium"
    private static let spendHost = "spend"
    private static let spendsHost = "spends"
    
    init?(_ url: URL) {
        guard url.scheme == Self.scheme else { return nil }
        
        switch url.host() {
        case Self.paymentHost:
            guard let id = UUID(uuidString: url.lastPathComponent) else { return nil }
            self = .payment(id)
        case Self.paymentsHost:
            self = .payments
        case Self.premiumHost:
            self = .premium
        case Self.spendHost:
            self = .spend
        case Self.spendsHost:
            self = .spends
        default:
            return nil
        }
    }
}
