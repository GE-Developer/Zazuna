//
//  MoreMenu.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct MoreMenu<Items: View>: View {
    let titles: CommonTitles
    let delete: @MainActor () -> Void
    
    @ViewBuilder let items: Items
    
    var body: some View {
        Menu {
            items
            DeleteButton(title: titles.delete, role: .destructive, action: delete)
        } label: {
            IconLabel(title: titles.menu, image: Image.system.more)
        }
    }
}
