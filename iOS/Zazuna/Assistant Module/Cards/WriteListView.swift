//
//  WriteListView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct WriteListView: View {
    let item: WriteListItem
    let canRun: Bool
    let tap: (CardTap) -> Void
    let open: (TargetRef) -> Void
    let edit: (TargetRef) -> Void
    let run: (AssistantOp, String) -> Void
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension WriteListView {
    private var content: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceM) {
            if let title = item.title {
                CardTitle(title: title)
            }
            
            ForEach(item.lines) { ChangeLineRow(item: $0) }
            
            if item.rows.isEmpty {
                empty
            } else {
                CardRowsView(
                    items: item.rows,
                    moreTitle: item.moreTitle,
                    isCollapsible: item.button == nil || item.hasTicks,
                    dividerInset: dividerInset
                ) { row, _ in
                    markedRow(row)
                }
            }
            
            if let note = item.note {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(Color.zazuna.secondaryText)
            }
            
            if let button = item.button {
                CardButton(item: button, action: tap)
            }
        }
    }
    
    private var empty: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(item.emptyText)
                .font(.subheadline)
                .foregroundStyle(Color.zazuna.secondaryText)
            
            if let search = item.search {
                LinkButton(title: search.title, action: { run(search.op, search.title) })
                    .disabled(!canRun)
            }
        }
    }
    
    @ViewBuilder
    private func markedRow(_ row: WriteRowItem) -> some View {
        if let isTicked = row.isTicked {
            Button(action: { tap(.tick(row.id)) }) {
                tickRow(row, isTicked: isTicked)
                    .contentShape(.rect)
            }
            .buttonStyle(.pressableWide)
            .pointerHighlight(.rect(cornerRadius: Metrics.smallRadius))
            .accessibilityAddTraits(isTicked ? .isSelected : [])
        } else {
            self.row(row)
                .padding(.leading, markSlot)
        }
    }
    
    private func tickRow(_ row: WriteRowItem, isTicked: Bool) -> some View {
        HStack(spacing: Metrics.iconSpacing) {
            (isTicked ? Image.system.selected : Image.system.unselected)
                .font(.title3)
                .foregroundStyle(isTicked ? Color.zazuna.accent : Color.zazuna.secondaryText)
                .frame(width: Metrics.spaceXL)
                .accessibilityHidden(true)
            
            self.row(row)
                .opacity(isTicked ? 1 : Metrics.contrastDimming)
        }
    }
    
    private func row(_ row: WriteRowItem) -> some View {
        VStack(alignment: .leading, spacing: Metrics.spaceXS) {
            if let record = row.record {
                CardRowView(item: record, open: { open(row, ref: $0) })
                    .padding(.leading, record.isDeleted ? inset : 0)
            }
            
            if let change = row.change {
                ChangeLineRow(item: change)
                    .padding(.leading, inset)
                    .padding(.bottom, Metrics.spaceXS)
            }
            
            if let effect = row.effect {
                Text(effect)
                    .font(.subheadline)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .padding(.leading, inset)
                    .padding(.bottom, Metrics.spaceXS)
            }
            
            if let status = row.status {
                CardStatusLine(item: status)
                    .frame(minHeight: Metrics.pillHeight)
                    .padding(.leading, inset)
            }
            
            if let button = row.button {
                CardButton(item: button, action: tap)
                    .padding(.leading, button.isProminent ? 0 : inset)
                    .padding(.bottom, button.isProminent ? 0 : Metrics.spaceS)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Logic
extension WriteListView {
    private var markSlot: CGFloat {
        item.hasTicks ? Metrics.spaceXL + Metrics.iconSpacing : 0
    }
    
    private var inset: CGFloat {
        let hasIcons = item.rows.contains { $0.record?.openedRef != nil }
        return hasIcons || item.hasTicks ? Metrics.iconSlot + Metrics.iconSpacing : 0
    }
    
    private var dividerInset: CGFloat {
        inset > 0 ? markSlot + inset : 0
    }
    
    private func open(_ row: WriteRowItem, ref: TargetRef) {
        if let editedRef = row.editedRef {
            edit(editedRef)
        } else {
            open(ref)
        }
    }
}
