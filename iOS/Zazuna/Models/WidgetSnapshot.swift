//
//  WidgetSnapshot.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct WidgetSnapshot: Codable, Equatable {
    let isPremium: Bool
    let premiumUntil: Date?
    let languageID: String
    let accentColor: AccentColor
    let baseCode: String
    
    let dues: [PaymentDue]
    let spends: SpendMonth?
    
    var pictureURLs: Set<String> {
        Set(dues.compactMap(\.icon.imageURL))
    }
    
    func isPremium(on date: Date) -> Bool {
        isPremium && date < premiumUntil ?? .distantFuture
    }
}
