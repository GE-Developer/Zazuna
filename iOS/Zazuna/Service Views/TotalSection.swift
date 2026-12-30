//
//  TotalSection.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct TotalSection<Item: Identifiable & Hashable, Row: View>: View {
    let group: TotalGroup<Item>
    
    @ViewBuilder let row: (Item) -> Row
    
    var body: some View {
        Section {
            CardRows(items: group.items, row: row)
        } header: {
            TotalSectionHeader(title: group.title, total: group.total)
        }
    }
}
