//
//  Color + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension Color {
    static let zazuna = ZazunaColor()
    
    var uiColor: UIColor {
        UIColor(self)
    }
}

struct ZazunaColor {
    @MainActor
    var accent: Color {
        accent(AccentColorManager.shared.currentColor)
    }
    
    @MainActor
    var accentStrong: Color {
        let accent = AccentColorManager.shared.currentColor
        return accentGradient(accent)[accent == .green ? 1 : 0]
    }
    
    @MainActor
    var glow: [Color] {
        AccentColorManager.shared.currentColor.glow.map { glow($0) }
    }
    
    var premiumGlow: [Color] {
        AccentColor.hamster.glow.map { glow($0) }
    }
    
    @MainActor
    var accentGradient: [Color] {
        accentGradient(AccentColorManager.shared.currentColor)
    }
    
    var halo: [Color] {
        [glow(.hamster).opacity(0.55), glow(.peach).opacity(0.22), clear]
    }
    
    let background = Color("Background")
    let groupBackground = Color("Group Background")
    let mainText = Color("Main Text")
    let secondaryText = Color("Secondary Text")
    let onAccent = Color("On Accent")
    let destructive = Color("Destructive")
    let warning = Color("Warning")
    let info = Color("Info")
    let income = Color("Income")
    let outflow = Color("Outflow")
    let facetInk = Color("Facet Ink")
    let tertiaryText = Color("Secondary Text").opacity(0.6)
    let hairline = Color("Secondary Text").opacity(0.25)
    let appleFill = Color("Apple Fill")
    let appleLabel = Color("Apple Label")
    let timeline = Color("Secondary Text").opacity(0.3)
    let shadow = Color("Shadow")
    let clear = Color.clear
    let white = Color.white
    let black = Color.black
    
    @MainActor
    func customGlyph(_ hex: String?) -> Color {
        HexColor(hex)?.isDark == true ? mainText : custom(hex)
    }
    
    @MainActor
    func share(_ color: ShareColor) -> Color {
        switch color {
        case .payment(let hex):
            return custom(hex)
        case .category(let index):
            guard let index, (0..<ShareColor.paletteSize).contains(index) else { return Color("Chart Other") }
            return Color("Chart \(index + 1)")
        case .income:
            return income
        case .outflow:
            return outflow
        case .tone(let tone):
            return glow(tone)
        }
    }
    
    @MainActor
    func selection(_ color: ShareColor, isDark: Bool) -> Color {
        share(color).opacity(isDark ? 0.28 : 0.18)
    }
    
    @MainActor
    func glow(_ hex: String?) -> [Color] {
        guard let hexColor = HexColor(hex), !hexColor.isDark else { return glow }
        return [0, 25, -25].map { color(hexColor.softened.hueShifted(by: $0)) }
    }
    
    func orbit(_ item: PremiumOrbitItem) -> Color {
        switch item {
        case .movies: Color("Accent Red")
        case .home: Color("Accent Indigo")
        case .music: Color("Accent Green")
        case .electricity: Color("Accent Hamster")
        case .games: Color("Accent Purple")
        case .internet: Color("Accent Teal")
        case .car: Color("Accent Blue")
        case .cloud: Color("Accent Pink")
        }
    }
    
    func accent(_ accentColor: AccentColor) -> Color {
        Color("Accent \(accentColor.rawValue.capitalized)")
    }
    
    func accentGradient(_ accentColor: AccentColor) -> [Color] {
        ["Start", "End"].map { Color("Accent \(accentColor.rawValue.capitalized) \($0)") }
    }
    
    func glow(_ tone: GlowTone) -> Color {
        Color("Glow \(tone.rawValue.capitalized)")
    }
    
    func facet(_ color: Color, shade: Double, opacity: Double) -> Color {
        let shaded = color.mix(with: shade > 0 ? white : black, by: abs(shade) * 0.14, in: .device)
        return background.mix(with: shaded, by: opacity, in: .device)
    }
    
    @MainActor
    private func custom(_ hex: String?) -> Color {
        HexColor(hex).map { color($0) } ?? accent
    }
    
    private func color(_ hex: HexColor) -> Color {
        Color(red: hex.red, green: hex.green, blue: hex.blue)
    }
}
