//
//  IconSlot.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct IconSlot<Icon: View>: View {
    @ViewBuilder let icon: Icon
    
    var body: some View {
        icon
            .font(.body)
            .frame(width: Metrics.iconSlot)
    }
}
