//
//  CategoryChips.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CategoryChips: View {
    let categories: [PaymentCategory]
    let titles: CommonTitles
    var hint: String?
    
    @Binding var selection: UUID?
    
    let edit: () -> Void
    
    private let editHitInset: CGFloat = 14
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension CategoryChips {
    private var content: some View {
        ChipsSection(title: titles.category, hint: hint, isPlain: true) {
            chips
        } accessory: {
            if !categories.isEmpty {
                editButton
            }
        }
    }
    
    private var chips: some View {
        ChoiceChips(
            items: categories,
            edge: .list,
            fill: Color.zazuna.groupBackground,
            title: { $0.title },
            image: { image(of: $0) },
            isSelected: { isSelected($0) },
            select: { toggle($0) }
        ) {
            if categories.isEmpty {
                addChip
            }
        }
        .onChange(of: categories) { dropMissingSelection() }
    }
    
    private var addChip: some View {
        Button(action: edit) {
            HStack(spacing: 6) {
                Image.system.plus
                    .accessibilityHidden(true)
                
                Text(titles.categoryEdit(isEmpty: true))
            }
            .chipShape()
            .foregroundStyle(Color.zazuna.accent)
            .overlay { Capsule().strokeBorder(Color.zazuna.accent, lineWidth: 1) }
        }
        .buttonStyle(.pressable)
        .pointerHighlight(.capsule)
        .accessibilityLabel(titles.categoryEditLabel(isEmpty: true))
    }
    
    private var editButton: some View {
        Button(action: edit) {
            Text(titles.categoryEdit(isEmpty: false))
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.zazuna.accent)
                .fitsOneLine()
                .tapArea(width: editHitInset, height: editHitInset)
        }
        .buttonStyle(.pressable)
        .pointerHighlight(.capsule)
        .accessibilityLabel(titles.categoryEditLabel(isEmpty: false))
    }
}

// MARK: - Logic
extension CategoryChips {
    private func image(of category: PaymentCategory) -> Image? {
        category.kind == .spending || category.kind == .income ? Image.system.category(category) : nil
    }
    
    private func isSelected(_ category: PaymentCategory) -> Bool {
        category.id == selection
    }
    
    private func toggle(_ category: PaymentCategory) {
        selection = isSelected(category) ? nil : category.id
    }
    
    private func dropMissingSelection() {
        guard let selection, !categories.contains(where: { $0.id == selection }) else { return }
        self.selection = nil
    }
}
