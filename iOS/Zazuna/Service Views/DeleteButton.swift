//
//  DeleteButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DeleteButton: View {
    let title: String
    var role: ButtonRole?
    let action: @MainActor () -> Void
    
    var body: some View {
        IconButton(title: title, image: Image.system.trash, role: role, action: action)
    }
}
