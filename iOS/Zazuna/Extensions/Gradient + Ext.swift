//
//  Gradient + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension Gradient {
    static let premium = LinearGradient(
        colors: Color.zazuna.premium,
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    
    static let premiumFill = LinearGradient(
        colors: Color.zazuna.premiumFill,
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    
    static func halo(radius: CGFloat) -> RadialGradient {
        RadialGradient(colors: Color.zazuna.halo, center: .center, startRadius: 0, endRadius: radius)
    }
}
