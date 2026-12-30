//
//  CardRows.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CardRows<Item: Identifiable, Row: View>: View {
    let items: [Item]
    
    @ViewBuilder let row: (Item) -> Row
    
    var body: some View {
        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
            row(item)
                .listRowBackground(RowBackground(position: RowPosition(index: index, count: items.count)))
                .cascadeRow()
        }
    }
}
