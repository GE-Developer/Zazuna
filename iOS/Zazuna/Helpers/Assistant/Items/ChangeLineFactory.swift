//
//  ChangeLineFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct ChangeLineFactory {
    let values: CardValueFormatter
    
    private let categories = CategoryStore.shared
    private let titles = CommonTitles()
    private let settings = SettingRowFactory()
    private let onCode = "on"
    
    func items(for lines: [ChangeLine], target: TargetRef?) -> [ChangeLineItem] {
        lines.enumerated().map { index, line in
            ChangeLineItem(
                id: index,
                title: title(of: line.field, target: target),
                before: line.before.flatMap { text(of: $0, field: line.field, target: target)?.nonEmpty },
                after: after(of: line, target: target)
            )
        }
    }
    
    func items(for proposal: DraftPayload) -> [ChangeLineItem] {
        var lines: [ChangeLine] = []
        if proposal.categoryID != nil || proposal.clears.contains(.category) {
            lines.append(ChangeLine(field: .record(.category), after: proposal.categoryID.map { .text($0.uuidString) }))
        }
        if let reminder = proposal.reminder {
            lines.append(ChangeLine(field: .record(.reminder), after: .text(reminder.rawValue)))
        }
        return items(for: lines, target: nil)
    }
    
    // MARK: - Titles
    
    private func title(of field: ChangeField, target: TargetRef?) -> String {
        switch field {
        case .record(let field): title(of: field, target: target)
        case .setting(let key): settings.title(of: key)
        }
    }
    
    private func title(of field: DraftField, target: TargetRef?) -> String {
        switch field {
        case .title: nameTitle(of: target)
        case .note: titles.note
        case .amount: amountTitle(of: target)
        case .currency: titles.currency
        case .date: dateTitle(of: target)
        case .endDate: L10n("PaymentForm.lastBillDate")
        case .deadline: L10n("Goals.deadline")
        case .dueDate: L10n("Debts.due")
        case .cycle: titles.cycle
        case .direction: L10n("Ledger.kind")
        case .reminder: L10n("PaymentForm.reminder")
        case .category, .code, .type, .saved, .goal, .asset, .debt, .unsure: titles.category
        }
    }
    
    private func nameTitle(of target: TargetRef?) -> String {
        switch target {
        case .spend, .income: titles.note
        default: titles.name
        }
    }
    
    private func amountTitle(of target: TargetRef?) -> String {
        switch target {
        case .debt: L10n("Debts.amount")
        case .asset: L10n("AssetForm.value")
        default: titles.amount
        }
    }
    
    private func dateTitle(of target: TargetRef?) -> String {
        switch target {
        case .payment: L10n("PaymentForm.firstBillDate")
        case .plan: L10n("Income.Plan.firstDate")
        default: titles.date
        }
    }
    
    // MARK: - Values
    
    private func after(of line: ChangeLine, target: TargetRef?) -> String {
        guard let after = line.after else { return L10n("Assistant.none") }
        return text(of: after, field: line.field, target: target) ?? L10n("Assistant.gone")
    }
    
    private func text(of value: FactValue, field: ChangeField, target: TargetRef?) -> String? {
        guard case .text(let code) = value else { return values.text(value) }
        
        let title: String? = switch field {
        case .record(.cycle): BillingCycle(rawValue: code)?.title
        case .record(.reminder): ReminderOffset(rawValue: code)?.title
        case .record(.direction): AssetEntryKind(rawValue: code)?.title ?? DebtKind(rawValue: code)?.title
        case .record(.category): categories.category(id: UUID(uuidString: code))?.title
        case .record(.code): categoryTitle(of: code, target: target)
        case .setting(.theme): AppTheme(rawValue: code)?.title
        case .setting(.accent): AccentColor(rawValue: code)?.title
        case .setting(.appIcon): AppIcon(rawValue: code)?.title
        case .setting(.language): Language.nativeName(of: code)
        case .setting(.entryCurrency) where code == AssistantSettings.mainEntry: L10n("Settings.entryCurrency.same")
        case .setting(.backgroundAnimation), .setting(.haptics), .setting(.balance): settings.switchText(code == onCode)
        case .record, .setting: nil
        }
        return field == .record(.category) ? title : title ?? code
    }
    
    private func categoryTitle(of code: String, target: TargetRef?) -> String? {
        switch target {
        case .debt: DebtCategory(rawValue: code)?.title
        case .asset: AssetCategory(rawValue: code)?.title
        case .ledgerEntry: AssetEntryCategory(rawValue: code)?.title
        default: nil
        }
    }
}
