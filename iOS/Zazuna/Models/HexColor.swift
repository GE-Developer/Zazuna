//
//  HexColor.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct HexColor: Hashable {
    let red: Double
    let green: Double
    let blue: Double
    
    var isDark: Bool {
        max(red, green, blue) < 96 / 255
    }
    
    var softened: Self {
        Self(hue: hue, saturation: min(saturation, 0.7), brightness: max(brightness, 0.85))
    }
    
    private var brightness: Double {
        max(red, green, blue)
    }
    
    private var saturation: Double {
        brightness > 0 ? spread / brightness : 0
    }
    
    private var hue: Double {
        guard spread > 0 else { return 0 }
        
        let sector = switch brightness {
        case red: (green - blue) / spread
        case green: (blue - red) / spread + 2
        default: (red - green) / spread + 4
        }
        
        return Self.normalized(sector * 60)
    }
    
    private var spread: Double {
        brightness - min(red, green, blue)
    }
    
    init?(_ hex: String?) {
        guard let hex, let value = UInt32(hex, radix: 16) else { return nil }
        
        red = Double(value >> 16 & 0xFF) / 255
        green = Double(value >> 8 & 0xFF) / 255
        blue = Double(value & 0xFF) / 255
    }
    
    private init(hue: Double, saturation: Double, brightness: Double) {
        func channel(_ offset: Double) -> Double {
            let position = (offset + hue / 60).truncatingRemainder(dividingBy: 6)
            return brightness * (1 - saturation * max(0, min(position, 4 - position, 1)))
        }
        
        red = channel(5)
        green = channel(3)
        blue = channel(1)
    }
    
    func hueShifted(by degrees: Double) -> Self {
        Self(
            hue: Self.normalized(hue + degrees),
            saturation: saturation,
            brightness: brightness
        )
    }
    
    private static func normalized(_ degrees: Double) -> Double {
        let rest = degrees.truncatingRemainder(dividingBy: 360)
        return rest < 0 ? rest + 360 : rest
    }
}
