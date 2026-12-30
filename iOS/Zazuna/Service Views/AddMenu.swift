//
//  AddMenu.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AddMenu<Items: View>: View {
    let title: String
    
    @ViewBuilder let items: Items
    
    var body: some View {
        Menu {
            items
        } label: {
            IconLabel(title: title, image: Image.system.plus)
        }
    }
}
