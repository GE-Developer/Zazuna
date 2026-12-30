//
//  AuthField.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AuthField: View {
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var isRevealed = false
    @Binding var text: String
    @FocusState.Binding var focus: AuthFieldKind?
    
    let kind: AuthFieldKind
    let title: String
    var prompt: String?
    var hint: String?
    var error: String?
    var revealTitle: String?
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension AuthField {
    private var content: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceS) {
            Text(title)
                .font(.footnote.weight(.medium))
                .foregroundStyle(Color.zazuna.secondaryText)
                .padding(.horizontal, Metrics.spaceS)
                .accessibilityHidden(true)
            box
            if let message = error ?? hint {
                FieldMessage(text: message, isError: error != nil)
                    .padding(.horizontal, Metrics.spaceS)
                    .accessibilityHidden(true)
            }
        }
    }
    
    private var box: some View {
        HStack(spacing: 0) {
            Image.system.field(kind)
                .font(.title3.weight(.light))
                .foregroundStyle(isFocused ? Color.zazuna.accent : Color.zazuna.tertiaryText)
                .frame(width: Metrics.fieldIconSlot)
                .accessibilityHidden(true)
            input
            if hasReveal {
                revealButton
            }
        }
        .padding(.leading, Metrics.spaceXS)
        .padding(.trailing, hasReveal ? Metrics.spaceXS : Metrics.spaceL)
        .frame(minHeight: Metrics.fieldHeight)
        .background(Color.zazuna.groupBackground, in: shape)
        .overlay {
            shape.strokeBorder(borderColor, lineWidth: borderWidth)
        }
        .contentShape(shape)
        .onTapGesture { focus = kind }
        .animation(.feedback, value: isFocused)
    }
    
    private var input: some View {
        field
            .focused($focus, equals: kind)
            .textContentType(contentType)
            .keyboardType(keyboard)
            .textInputAutocapitalization(kind == .name ? .words : .never)
            .autocorrectionDisabled()
            .font(.body)
            .accessibilityHint(error ?? hint ?? "")
    }
    
    @ViewBuilder
    private var field: some View {
        if kind.isPassword {
            SecureField(title, text: $text, prompt: promptText)
                .foregroundStyle(isRevealed ? Color.zazuna.clear : Color.zazuna.mainText)
                .tint(isRevealed ? Color.zazuna.clear : Color.zazuna.accent)
                .overlay(alignment: .leading) {
                    if isRevealed {
                        Text(verbatim: text)
                            .foregroundStyle(Color.zazuna.mainText)
                            .lineLimit(1)
                            .truncationMode(.head)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityValue(isRevealed ? text : "")
        } else {
            TextField(title, text: $text, prompt: promptText)
                .foregroundStyle(Color.zazuna.mainText)
        }
    }
    
    private var revealButton: some View {
        Button {
            withAnimation(.feedback) { isRevealed.toggle() }
        } label: {
            Label {
                Text(revealTitle ?? title)
            } icon: {
                Image.system.reveal(isRevealed)
                    .contentTransition(.symbolEffect(.replace))
            }
            .labelStyle(.iconOnly)
            .foregroundStyle(Color.zazuna.secondaryText)
            .frame(width: Metrics.hitTarget, height: Metrics.hitTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.pressable)
        .pointerHighlight(.circle)
        .opacity(text.isEmpty ? 0 : 1)
        .disabled(text.isEmpty)
        .accessibilityHidden(text.isEmpty)
        .accessibilityAddTraits(isRevealed ? .isSelected : [])
    }
}

// MARK: - Logic
extension AuthField {
    private var isFocused: Bool {
        focus == kind
    }
    
    private var hasReveal: Bool {
        kind.isPassword && revealTitle != nil
    }
    
    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Metrics.controlRadius)
    }
    
    private var promptText: Text? {
        prompt.map { Text($0).foregroundStyle(Color.zazuna.tertiaryText) }
    }
    
    private var borderColor: Color {
        if error != nil { return Color.zazuna.destructive }
        if isFocused { return Color.zazuna.accent }
        return contrast == .increased ? Color.zazuna.tertiaryText : Color.zazuna.clear
    }
    
    private var borderWidth: CGFloat {
        error != nil || isFocused ? Metrics.selectionLine : Metrics.slotLine
    }
    
    private var keyboard: UIKeyboardType {
        switch kind {
        case .name: .default
        case .email: .emailAddress
        case .password, .newPassword, .code: .asciiCapable
        }
    }
    
    private var contentType: UITextContentType {
        switch kind {
        case .name: .givenName
        case .email: .username
        case .password: .password
        case .newPassword: .newPassword
        case .code: .oneTimeCode
        }
    }
}
