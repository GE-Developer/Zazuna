//
//  AuthCodeField.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AuthCodeField: View {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title2) private var cellHeight = Metrics.codeCellHeight
    @State private var shakes = 0
    @State private var selection: TextSelection?
    @Binding var code: String
    @FocusState.Binding var focus: AuthFieldKind?
    
    let title: String
    var length = AuthValidator.codeLength
    var hint: String?
    var error: String?
    
    var body: some View {
        content
            .onChange(of: error) { _, error in
                guard error != nil, !reduceMotion else { return }
                shakes += 1
            }
    }
}

// MARK: - Builder
extension AuthCodeField {
    private var content: some View {
        VStack(spacing: Metrics.spaceM) {
            cells
            if let message = error ?? hint {
                FieldMessage(text: message, isError: error != nil, alignment: .center)
                    .accessibilityHidden(true)
            }
        }
    }
    
    private var cells: some View {
        ZStack {
            HStack(spacing: Metrics.spaceS) {
                ForEach(0..<length, id: \.self) { index in
                    cell(at: index)
                }
            }
            .contentShape(.rect)
            .onTapGesture { focus = .code }
            .accessibilityHidden(true)
            input
        }
        .environment(\.layoutDirection, .leftToRight)
        .frame(maxWidth: .infinity)
        .opacity(isEnabled ? 1 : Metrics.disabledOpacity)
        .keyframeAnimator(initialValue: CGFloat.zero, trigger: shakes) { view, offset in
            view.offset(x: offset)
        } keyframes: { _ in
            LinearKeyframe(Metrics.shakeOffset, duration: Metrics.shakeStep)
            LinearKeyframe(-Metrics.shakeOffset, duration: Metrics.shakeStep * 2)
            LinearKeyframe(Metrics.shakeOffset / 2, duration: Metrics.shakeStep * 2)
            LinearKeyframe(.zero, duration: Metrics.shakeStep)
        }
    }
    
    private var input: some View {
        TextField(title, text: $code, selection: $selection, prompt: Text(verbatim: ""))
        .focused($focus, equals: .code)
        .keyboardType(.numberPad)
        .textContentType(.oneTimeCode)
        .autocorrectionDisabled()
        .font(.title2)
        .foregroundStyle(Color.zazuna.clear)
        .tint(Color.zazuna.clear)
        .frame(maxWidth: .infinity, minHeight: cellHeight)
        .onChange(of: selection) { keepCaretAtEnd() }
        .onChange(of: code) { keepCaretAtEnd() }
        .accessibilityValue(spokenCode)
        .accessibilityHint(error ?? hint ?? "")
    }
    
    private func cell(at index: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: Metrics.codeCellRadius)
        return Text(verbatim: digit(at: index))
            .font(.title2.weight(.medium))
            .monospacedDigit()
            .minimumScaleFactor(Metrics.numberMinScale)
            .foregroundStyle(Color.zazuna.mainText)
            .frame(maxWidth: Metrics.codeCellWidth, minHeight: cellHeight)
            .background(Color.zazuna.groupBackground, in: shape)
            .overlay {
                shape.strokeBorder(borderColor(at: index), lineWidth: borderWidth(at: index))
            }
            .animation(.default, value: activeIndex)
    }
}

// MARK: - Logic
extension AuthCodeField {
    private var activeIndex: Int? {
        focus == .code ? min(code.count, length - 1) : nil
    }
    
    private var spokenCode: String {
        code.map(String.init).joined(separator: " ")
    }
    
    private func keepCaretAtEnd() {
        let end = TextSelection(insertionPoint: code.endIndex)
        if selection != end {
            selection = end
        }
    }
    
    private func digit(at index: Int) -> String {
        let digits = Array(code)
        return index < digits.count ? String(digits[index]) : ""
    }
    
    private func borderColor(at index: Int) -> Color {
        if error != nil { return Color.zazuna.destructive }
        if index == activeIndex { return Color.zazuna.accent }
        return contrast == .increased ? Color.zazuna.tertiaryText : Color.zazuna.clear
    }
    
    private func borderWidth(at index: Int) -> CGFloat {
        error != nil || index == activeIndex ? Metrics.selectionLine : Metrics.slotLine
    }
}
