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
    let unlock: () -> Void
    let delete: (Item) -> Void
    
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
            ForEach(items, content: lockedRow)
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
        .swipeActions { deleteButton(for: item).tint(Color.zazuna.destructive) }
        .contextMenu { deleteButton(for: item, role: .destructive) }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private func deleteButton(for item: Item, role: ButtonRole? = nil) -> some View {
        Button(role: role, action: { delete(item) }) {
            IconLabel(title: deleteTitle, image: Image.system.trash)
        }
    }
}
