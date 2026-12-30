//
//  AmountKeypadField.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import UIKit

struct AmountKeypadField: UIViewRepresentable {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.locale) private var locale
    
    let title: String
    let placeholder: String
    let separator: String?
    var textColor: Color?
    var fontSize: CGFloat = 20
    var isCentered = false
    
    @Binding var isActive: Bool
    @Binding var text: String
    
    private let keypadHeight: CGFloat = 280
    
    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, isActive: $isActive)
    }
    
    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.font = font
        field.textColor = uiTextColor
        field.attributedPlaceholder = NSAttributedString(string: placeholder, attributes: [.foregroundColor: Color.zazuna.secondaryText.uiColor])
        field.accessibilityLabel = title
        field.keyboardType = .decimalPad
        field.semanticContentAttribute = semanticContent
        field.textAlignment = textAlignment
        field.delegate = context.coordinator
        field.inputAssistantItem.leadingBarButtonGroups = []
        field.inputAssistantItem.trailingBarButtonGroups = []
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.setContentHuggingPriority(.required, for: .vertical)
        field.addTarget(context.coordinator, action: #selector(Coordinator.textChanged), for: .editingChanged)
        field.inputView = keypad(for: field, coordinator: context.coordinator)
        return field
    }
    
    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.text = $text
        context.coordinator.isActive = $isActive
        field.inputView?.overrideUserInterfaceStyle = colorScheme == .dark ? .dark : .light
        field.textColor = uiTextColor
        field.font = font
        field.semanticContentAttribute = semanticContent
        field.textAlignment = textAlignment
        field.accessibilityLabel = title
        
        if context.coordinator.separator != separator || context.coordinator.digits != digits {
            field.inputView = keypad(for: field, coordinator: context.coordinator)
            field.reloadInputViews()
        }
        
        if !isActive, field.isFirstResponder {
            field.resignFirstResponder()
        }
        
        guard field.text != text else { return }
        
        let offset = field.selectedTextRange.map { field.offset(from: $0.end, to: field.endOfDocument) } ?? 0
        field.text = text
        
        if let caret = field.position(from: field.endOfDocument, offset: -offset) {
            field.selectedTextRange = field.textRange(from: caret, to: caret)
        }
    }
    
    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {
        var text: Binding<String>
        var isActive: Binding<Bool>
        var separator: String?
        var digits: [String] = []
        
        init(text: Binding<String>, isActive: Binding<Bool>) {
            self.text = text
            self.isActive = isActive
        }
        
        @objc func textChanged(_ field: UITextField) {
            text.wrappedValue = field.text ?? ""
        }
        
        func textFieldDidBeginEditing(_ textField: UITextField) {
            Task { @MainActor [weak textField] in
                guard let textField else { return }
                textField.selectedTextRange = textField.textRange(from: textField.endOfDocument, to: textField.endOfDocument)
            }
            guard !isActive.wrappedValue else { return }
            isActive.wrappedValue = true
        }
        
        func textFieldDidEndEditing(_ textField: UITextField) {
            guard isActive.wrappedValue else { return }
            isActive.wrappedValue = false
        }
        
        func textField(
            _ textField: UITextField,
            shouldChangeCharactersIn range: NSRange,
            replacementString string: String
        ) -> Bool {
            string.count != 1 || string.allSatisfy { $0.isNumber || ",.\(separator ?? "")".contains($0) }
        }
        
        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            textField.resignFirstResponder()
        }
    }
}

// MARK: - Logic
extension AmountKeypadField {
    private var font: UIFont {
        .monospacedDigitSystemFont(ofSize: fontSize, weight: isCentered ? .medium : .semibold)
    }
    
    private var uiTextColor: UIColor? {
        textColor?.uiColor
    }
    
    private var digits: [String] {
        AmountParser(locale: locale).digits
    }
    
    private var semanticContent: UISemanticContentAttribute {
        layoutDirection == .rightToLeft ? .forceRightToLeft : .forceLeftToRight
    }
    
    private var textAlignment: NSTextAlignment {
        guard !isCentered else { return .center }
        return layoutDirection == .rightToLeft ? .right : .left
    }
    
    private func keypad(for field: UITextField, coordinator: Coordinator) -> UIView {
        coordinator.separator = separator
        coordinator.digits = digits
        
        let keypad = AmountKeypad(
            separator: separator,
            digits: coordinator.digits,
            insert: { [weak field] in
                field?.insertText($0)
                field?.sendActions(for: .editingChanged)
            },
            delete: { [weak field] in
                field?.deleteBackward()
                field?.sendActions(for: .editingChanged)
            }
        )
        
        let content = UIHostingConfiguration { keypad }
            .margins(.all, 0)
            .makeContentView()
        let view = UIInputView(
            frame: CGRect(x: 0, y: 0, width: 0, height: keypadHeight),
            inputViewStyle: .keyboard
        )
        
        view.overrideUserInterfaceStyle = colorScheme == .dark ? .dark : .light
        content.frame = view.bounds
        content.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(content)
        return view
    }
}
