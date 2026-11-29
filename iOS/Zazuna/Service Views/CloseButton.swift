//
//  CloseButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CloseButton: View {
    @Environment(\.dismiss) private var dismiss
    
    let title: String
    
    var body: some View {
        Button(action: { dismiss() }) {
            IconLabel(title: title, image: Image.system.close)
        }
        .keyboardShortcut(.cancelAction)
    }
}
