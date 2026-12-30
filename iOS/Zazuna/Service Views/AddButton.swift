//
//  AddButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AddButton: View {
    let title: String
    let action: @MainActor () -> Void
    
    var body: some View {
        IconButton(title: title, image: Image.system.plus, action: action)
    }
}
