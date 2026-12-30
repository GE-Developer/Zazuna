//
//  IconButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct IconButton: View {
    let title: String
    let image: Image
    var role: ButtonRole?
    let action: @MainActor () -> Void
    
    var body: some View {
        Button(role: role, action: action) {
            IconLabel(title: title, image: image)
        }
    }
}
