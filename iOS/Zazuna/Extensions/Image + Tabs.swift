//
//  Image + Tabs.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension SystemImage {
    func tab(_ tab: RootTab) -> Image {
        switch tab {
        case .trends: barChart
        case .home: cart
        case .income: banknote
        case .assets: bank
        }
    }
}
