//
//  DraftRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DraftRow: View {
    let item: DraftRowItem
    let goals: [GoalItem]
    let goalTitle: String
    let newGoalTitle: String
    let tap: (CardTap) -> Void
    let edit: (TargetRef) -> Void
    
    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, Metrics.spaceXS)
            .padding(.bottom, item.button?.isProminent == true ? 0 : Metrics.spaceXS)
    }
}

// MARK: - Builder
extension DraftRow {
    private var content: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceS) {
            if let record = item.record {
                CardRowView(item: record, open: edit)
            } else {
                draft
                    .accessibilityElement(children: .combine)
            }
            
            if let status = item.status {
                CardStatusLine(item: status)
                    .padding(.leading, titleInset)
            }
            
            if let button = item.button {
                CardButton(item: button, action: tap)
                    .padding(.leading, button.isProminent ? 0 : titleInset)
            } else if item.isGoalNeeded {
                goalMenu
                    .padding(.leading, titleInset)
            }
        }
    }
    
    private var draft: some View {
        ListRow(height: .avatar, valueShare: Metrics.moneyShare) {
            icon
        } title: {
            titles
        } value: {
            value
        }
    }
    
    @ViewBuilder
    private var icon: some View {
        if let service = item.service {
            PaymentIconView(name: item.title, colorHex: service.colorHex, icon: service.icon)
        } else if let category = item.category {
            TintedIcon(image: Image.system.category(category), color: .category(index: category.colorIndex))
        } else {
            TintedIcon(image: image, color: .payment(hex: nil))
        }
    }
    
    private var titles: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
            Text(item.title)
                .foregroundStyle(Color.zazuna.mainText)
                .lineLimit(2)
            
            Group {
                ForEach(Array(item.details.enumerated()), id: \.offset) { _, detail in
                    Text(detail)
                        .foregroundStyle(Color.zazuna.secondaryText)
                }
                
                ForEach(Array(item.marks.enumerated()), id: \.offset) { _, mark in
                    Text(mark)
                        .foregroundStyle(Color.zazuna.warning)
                }
            }
            .font(.caption)
        }
        .multilineTextAlignment(.leading)
    }
    
    @ViewBuilder
    private var value: some View {
        if let amount = item.amount {
            RowValue(money: amount, subtitle: item.day)
        } else if let day = item.day {
            Text(day)
                .font(.caption)
                .foregroundStyle(Color.zazuna.secondaryText)
        }
    }
    
    private var goalMenu: some View {
        Menu {
            ForEach(goals) { goal in
                Button(action: { tap(.goal(row: item.id, goalID: goal.id)) }) {
                    IconLabel(title: goal.goal.name, image: Image.system.goal(goal.goal.icon))
                }
            }
            
            if item.type == .goalDeposit {
                Divider()
                IconButton(title: newGoalTitle, image: Image.system.plus, action: { tap(.goal(row: item.id, goalID: nil)) })
            }
        } label: {
            CardButtonLabel(title: goalTitle, image: Image.system.expand)
        }
        .buttonStyle(.pressable)
        .pointerHighlight(.rect(cornerRadius: Metrics.hitTarget / 2))
    }
}

// MARK: - Logic
extension DraftRow {
    private var titleInset: CGFloat {
        Metrics.iconSlot + Metrics.iconSpacing
    }
    
    private var image: Image {
        switch item.type {
        case .spend: Image.system.flow(.spending)
        case .income: Image.system.flow(.income)
        case .subscription: Image.system.flow(.subscription)
        case .bill: Image.system.flow(.expense)
        case .regularIncome: Image.system.recurring
        case .goalDeposit: Image.system.goalMove(.deposit)
        case .goalWithdrawal: Image.system.goalMove(.withdrawal)
        case .newGoal: Image.system.goal(.star)
        case .debt: Image.system.debt(.other)
        case .repayment: Image.system.repayment
        case .asset: Image.system.assets
        case .ledgerEntry: Image.system.document
        case .category: Image.system.category
        case .balance: Image.system.balanceAdjustment
        }
    }
}
