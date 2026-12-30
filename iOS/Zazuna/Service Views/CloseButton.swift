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
        IconButton(title: title, image: Image.system.close, action: { dismiss() })
            .keyboardShortcut(.cancelAction)
    }
}
