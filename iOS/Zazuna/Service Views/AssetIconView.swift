//
//  AssetIconView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AssetIconView: View {
    let icon: AssetIcon
    let color: ShareColor
    
    var size = Metrics.iconSlot
    
    var body: some View {
        TintedIcon(image: Image.system.asset(icon), color: color, size: size)
    }
}
