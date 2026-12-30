//
//  CardTitle.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CardTitle: View {
    let title: String
    
    var body: some View {
        Text(title)
            .font(.headline)
            .foregroundStyle(Color.zazuna.mainText)
            .accessibilityAddTraits(.isHeader)
    }
}
