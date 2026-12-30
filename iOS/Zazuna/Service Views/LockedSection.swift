//
//  LockedSection.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct LockedSection<Item: Identifiable, Row: View>: View {
    let kind: LockedKind
    let items: [Item]
    let deleteTitle: String
    let unlock: @MainActor () -> Void
    let delete: @MainActor (Item) -> Void
    
    @ViewBuilder let row: (Item) -> Row
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension LockedSection {
    @ViewBuilder
    private var content: some View {
        if !items.isEmpty {
            section
        }
    }
    
    private var section: some View {
        Section {
            CardRows(items: items) { lockedRow($0) }
        } header: {
            SectionTitle(title: kind.title)
        } footer: {
            FormHint(text: kind.message)
        }
    }
    
    private func lockedRow(_ item: Item) -> some View {
        Button(action: unlock) {
            LockedRow { row(item) }
        }
        .accessibilityLabel(kind.rowTitle)
        .accessibilityHint(kind.rowHint)
        .swipeActions { DeleteButton(title: deleteTitle, action: { delete(item) }).tint(Color.zazuna.destructive) }
        .contextMenu { DeleteButton(title: deleteTitle, role: .destructive, action: { delete(item) }) }
        .listRowInsets(EdgeInsets())
    }
}
