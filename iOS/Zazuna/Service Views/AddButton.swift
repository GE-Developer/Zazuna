//
//  AddButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AddButton: View {
    let title: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            IconLabel(title: title, image: Image.system.plus)
        }
    }
}
