//
//  ShareDot.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ShareDot: View {
    let color: ShareColor
    var size = Metrics.dot
    
    var body: some View {
        Circle()
            .fill(Color.zazuna.share(color))
            .frame(width: size, height: size)
    }
}
