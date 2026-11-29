//
//  AssetRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AssetRow: View {
    let item: AssetItem
    var placeholder = ""
    var placeholderLabel = ""
    
    var body: some View {
        content
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Builder
extension AssetRow {
    private var content: some View {
        ListRow(height: .avatar, valueShare: Metrics.moneyShare) {
            AssetIconView(icon: item.asset.icon, color: .asset(item.asset.category))
        } title: {
            titles
        } value: {
            VStack(alignment: .trailing, spacing: 2) {
                RowValue(money: item.amount, subtitle: item.convertedText)
                
                if let ledger = item.ledger {
                    ledgerLine(ledger)
                }
            }
        }
    }
    
    private func ledgerLine(_ ledger: LedgerLine) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) {
                ledgerAmount(ledger)
                ledgerPeriod(ledger)
            }
            
            VStack(alignment: .trailing, spacing: 0) {
                ledgerAmount(ledger)
                ledgerPeriod(ledger)
            }
        }
        .font(.caption)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ledger.accessibilityLabel)
    }
    
    private func ledgerAmount(_ ledger: LedgerLine) -> some View {
        MoneyLabel(money: ledger.amount)
            .fontDesign(.monospaced)
            .foregroundStyle(ledger.isIncome ? Color.zazuna.income : Color.zazuna.mainText)
    }
    
    private func ledgerPeriod(_ ledger: LedgerLine) -> some View {
        Text(ledger.period)
            .foregroundStyle(Color.zazuna.secondaryText)
            .multilineTextAlignment(.trailing)
    }
    
    private var titles: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(isNameEmpty ? placeholder : item.asset.name)
                .foregroundStyle(isNameEmpty ? Color.zazuna.secondaryText : Color.zazuna.mainText)
                .accessibilityLabel(isNameEmpty ? placeholderLabel : item.asset.name)
            Group {
                Text(item.categoryTitle)
                
                if let note = item.noteLine {
                    Text(note)
                }
            }
            .font(.caption)
            .foregroundStyle(Color.zazuna.secondaryText)
        }
        .lineLimit(2)
        .multilineTextAlignment(.leading)
    }
}

// MARK: - Logic
extension AssetRow {
    private var isNameEmpty: Bool {
        item.asset.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
