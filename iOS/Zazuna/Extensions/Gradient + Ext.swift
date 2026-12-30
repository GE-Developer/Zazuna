//
//  Gradient + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension Gradient {
    @MainActor
    static var accent: LinearGradient {
        LinearGradient(colors: Color.zazuna.accentGradient, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    
    static let premiumShine = LinearGradient(
        colors: [Color.zazuna.white.opacity(0), Color.zazuna.white.opacity(0.3), Color.zazuna.white.opacity(0)],
        startPoint: .leading,
        endPoint: .trailing
    )
    
    static func halo(radius: CGFloat) -> RadialGradient {
        RadialGradient(colors: Color.zazuna.halo, center: .center, startRadius: 0, endRadius: radius)
    }
}
