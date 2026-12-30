//
//  GoalSplitSection.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct GoalSplitSection<Extra: View>: View {
    let title: String
    let goals: [Goal]
    let currency: String
    let hint: String?
    var isWarning = false
    
    @Binding var draft: GoalSplitDraft
    
    @FocusState.Binding var focus: InputField?
    
    let select: @MainActor (Goal) -> Void
    
    @ViewBuilder let extra: Extra
    
    var body: some View {
        Section {
            FormField(title: title) {
                ChoiceChips(
                    items: goals,
                    title: { $0.name },
                    image: { Image.system.goal($0.icon) },
                    isSelected: { draft.isSelected($0.id) },
                    select: select
                ) {}
            }
            
            ForEach(draft.parts) { part in
                row(part.goalID)
            }
            
            extra
        } footer: {
            footer
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}

extension GoalSplitSection where Extra == EmptyView {
    init(
        title: String,
        goals: [Goal],
        currency: String,
        hint: String?,
        isWarning: Bool = false,
        draft: Binding<GoalSplitDraft>,
        focus: FocusState<InputField?>.Binding,
        select: @escaping @MainActor (Goal) -> Void
    ) {
        self.init(
            title: title,
            goals: goals,
            currency: currency,
            hint: hint,
            isWarning: isWarning,
            draft: draft,
            focus: focus,
            select: select
        ) {
            EmptyView()
        }
    }
}

// MARK: - Builder
extension GoalSplitSection {
    private func row(_ goalID: UUID) -> some View {
        let input = draft.parts.first { $0.goalID == goalID }?.amount ?? AmountInput(nil)
        
        return AmountRow(
            title: name(of: goalID),
            placeholder: input.placeholder,
            unit: input.unit(for: currency),
            separator: input.separator(for: currency),
            isIncome: true,
            field: .split(goalID),
            text: text(of: goalID),
            focus: $focus
        )
        .onChange(of: input.text) { draft.sanitize(goalID, for: currency) }
        .onChange(of: currency) { draft.sanitize(goalID, for: currency) }
    }
    
    @ViewBuilder
    private var footer: some View {
        if let hint {
            Text(hint)
                .foregroundStyle(isWarning ? Color.zazuna.warning : Color.zazuna.secondaryText)
        }
    }
}

// MARK: - Logic
extension GoalSplitSection {
    private func text(of goalID: UUID) -> Binding<String> {
        Binding {
            draft.parts.first { $0.goalID == goalID }?.amount.text ?? ""
        } set: { text in
            draft.setText(text, of: goalID)
        }
    }
    
    private func name(of goalID: UUID) -> String {
        goals.first { $0.id == goalID }?.name ?? ""
    }
}
