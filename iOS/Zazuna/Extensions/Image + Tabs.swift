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
        case .trends: Image(systemName: "chart.bar.xaxis")
        case .home: Image(systemName: "cart")
        case .income: Image(systemName: "banknote")
        case .assets: Image(systemName: "building.columns")
        }
    }
}
