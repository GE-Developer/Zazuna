//
//  PreviewSection.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PreviewSection<Row: View>: View {
    @ViewBuilder let row: Row
    
    var body: some View {
        Section {
            row
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}
