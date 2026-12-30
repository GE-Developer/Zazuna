//
//  AmountHero.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import UIKit

struct AmountHero<Accessory: View>: View {
    @Environment(\.keypadFocus) private var isKeypadActive
    @Environment(\.isPickingCurrency) private var isPickingCurrency
    @ScaledMetric(relativeTo: .largeTitle) private var baseSize: CGFloat = 52
    @State private var selection: TextSelection?
    @State private var shownHint: String?
    @State private var lineWidth: CGFloat = 0
    
    let titles: CommonTitles
    var title: String?
    var isIncome = false
    var isCurrencyShown = true
    var isCurrencyEnabled = true
    var hint: String?
    var isNegative: Binding<Bool>?
    
    @Binding var amount: AmountInput
    @Binding var currency: String
    
    @FocusState.Binding var focus: InputField?
    
    @ViewBuilder let accessory: Accessory
    
    private let field = InputField.amount
    private let sign = "+"
    private let minusSign = "\u{2212}"
    private let maxSize: CGFloat = 72
    private let lineScale: CGFloat = 1.25
    private let fitShare: CGFloat = 0.94
    private let conversion = AmountConversion()
    
    var body: some View {
        content
            .onAppear { shownHint = hint }
            .onChange(of: hint) { updateHint() }
            .onChange(of: isEditing) { editingChanged() }
            .onChange(of: amount.text) { sanitize() }
            .onChange(of: currency) { sanitize() }
    }
}

extension AmountHero where Accessory == EmptyView {
    init(
        titles: CommonTitles,
        title: String? = nil,
        isIncome: Bool = false,
        isCurrencyShown: Bool = true,
        hint: String? = nil,
        isNegative: Binding<Bool>? = nil,
        amount: Binding<AmountInput>,
        currency: Binding<String>,
        focus: FocusState<InputField?>.Binding
    ) {
        self.init(
            titles: titles,
            title: title,
            isIncome: isIncome,
            isCurrencyShown: isCurrencyShown,
            hint: hint,
            isNegative: isNegative,
            amount: amount,
            currency: currency,
            focus: focus
        ) {
            EmptyView()
        }
    }
}

// MARK: - Builder
extension AmountHero {
    private var content: some View {
        Section {
            VStack(spacing: Metrics.controlGap) {
                VStack(spacing: Metrics.spaceS) {
                    VStack(spacing: Metrics.labelGap) {
                        if let title {
                            Text(title)
                                .font(.subheadline)
                                .foregroundStyle(Color.zazuna.secondaryText)
                                .multilineTextAlignment(.center)
                                .accessibilityHidden(true)
                        }
                        
                        amountLine
                    }
                    
                    if hasCurrencyRow {
                        currencyRow
                    }
                    
                    if let shownHint {
                        Text(shownHint)
                            .font(.footnote)
                            .foregroundStyle(Color.zazuna.secondaryText)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                
                accessory
            }
            .frame(maxWidth: .infinity)
        }
        .clearRow(top: Metrics.heroTop, side: Metrics.listMargin)
    }
    
    private var amountLine: some View {
        HStack(spacing: Metrics.spaceXS) {
            sides(isLeading: true)
                .hidden()
            input
            sides(isLeading: false)
                .hidden()
        }
        .overlay { decorations }
        .font(.system(size: fontSize, weight: .medium).monospacedDigit())
        .foregroundStyle(textColor)
        .lineLimit(1)
        .frame(minHeight: lineHeight)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { lineWidth = $0 }
    }
    
    @ViewBuilder
    private var input: some View {
        if isPad {
            AmountKeypadField(
                title: accessibilityTitle,
                placeholder: amount.zero,
                separator: amount.separator(for: currency),
                textColor: textColor,
                fontSize: fontSize,
                isCentered: true,
                isActive: isKeypadActive,
                text: $amount.text
            )
            .frame(maxWidth: .infinity)
            .accessibilityHint(isCurrencyShown ? "" : currencyName)
        } else {
            TextField(
                accessibilityTitle,
                text: $amount.text,
                selection: $selection,
                prompt: Text(amount.zero).foregroundStyle(Color.zazuna.secondaryText)
            )
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.center)
            .focused($focus, equals: field)
            .frame(maxWidth: .infinity)
            .accessibilityHint(isCurrencyShown ? "" : currencyName)
        }
    }
    
    private var decorations: some View {
        HStack(spacing: Metrics.spaceXS) {
            sides(isLeading: true)
            Text(displayedText)
                .hidden()
            sides(isLeading: false)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
    
    private func sides(isLeading: Bool) -> some View {
        ZStack(alignment: isLeading ? .trailing : .leading) {
            signLabel
                .opacity(isLeading && !isSignBesideUnit ? 1 : 0)
            HStack(spacing: Metrics.spaceXS) {
                if isSignBesideUnit {
                    signLabel
                }
                Text(unit)
                    .foregroundStyle(Color.zazuna.secondaryText)
            }
            .opacity(isLeading ? 0 : 1)
        }
    }
    
    private var signLabel: some View {
        Text(signText)
            .foregroundStyle(signColor)
    }
    
    private var currencyRow: some View {
        HStack(spacing: Metrics.spaceM) {
            if let isNegative {
                signButton(isNegative)
            }
            
            if isCurrencyShown, let isPickingCurrency {
                currencyChip(isPickingCurrency)
            }
            
            if let conversionText {
                conversionLine(conversionText)
            }
        }
    }
    
    private func signButton(_ isNegative: Binding<Bool>) -> some View {
        Button(action: { isNegative.wrappedValue.toggle() }) {
            Image.system.sign
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isMinus ? Color.zazuna.onAccent : Color.zazuna.mainText)
                .frame(width: Metrics.hitTarget, height: Metrics.hitTarget)
                .background(isMinus ? Color.zazuna.accent : Color.zazuna.groupBackground, in: .circle)
                .animation(.feedback, value: isMinus)
        }
        .buttonStyle(.pressable)
        .pointerHighlight(.circle)
        .accessibilityLabel(titles.minus)
        .accessibilityAddTraits(isMinus ? .isSelected : [])
    }
    
    private func currencyChip(_ isPicking: Binding<Bool>) -> some View {
        Button(action: { isPicking.wrappedValue = true }) {
            HStack(spacing: Metrics.spaceXS) {
                Text(currency)
                    .fontWeight(.semibold)
                Image.system.expand
                    .font(.caption.weight(.bold))
                    .accessibilityHidden(true)
            }
            .chipShape()
            .foregroundStyle(isCurrencyEnabled ? Color.zazuna.mainText : Color.zazuna.secondaryText)
            .background(Color.zazuna.groupBackground, in: .capsule)
        }
        .buttonStyle(.pressable)
        .pointerHighlight(.capsule)
        .disabled(!isCurrencyEnabled)
        .accessibilityLabel(titles.currency)
        .accessibilityValue(currencyName)
    }
    
    private func conversionLine(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(Color.zazuna.secondaryText)
            .fitsOneLine()
            .accessibilityLabel(spokenConversion ?? "")
            .accessibilityHidden(spokenConversion == nil)
    }
}

// MARK: - Logic
extension AmountHero {
    private var isPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }
    
    private var isEditing: Bool {
        isPad ? isKeypadActive.wrappedValue : focus == field
    }
    
    private var textColor: Color {
        isIncome ? Color.zazuna.income : Color.zazuna.mainText
    }
    
    private var signColor: Color {
        guard amount.value != nil else { return Color.zazuna.secondaryText }
        return isMinus ? Color.zazuna.mainText : Color.zazuna.income
    }
    
    private var isMinus: Bool {
        isNegative?.wrappedValue == true
    }
    
    private var signedValue: Decimal? {
        guard isMinus, let value = amount.value, value != 0 else { return amount.value }
        return -value
    }
    
    private var accessibilityTitle: String {
        let name = title ?? titles.amount
        return isMinus ? name + ", " + titles.minus : name
    }
    
    private var conversionText: String? {
        conversion.text(for: signedValue, code: currency) ?? conversion.zeroText(for: currency)
    }
    
    private var spokenConversion: String? {
        conversion.spokenText(for: signedValue, code: currency)
    }
    
    private var hasCurrencyRow: Bool {
        (isCurrencyShown && isPickingCurrency != nil) || conversionText != nil || isNegative != nil
    }
    
    private var unit: String {
        amount.unit(for: currency)
    }
    
    private var signText: String {
        guard !isMinus else { return minusSign }
        return isIncome ? sign : ""
    }
    
    private var isSignBesideUnit: Bool {
        !signText.isEmpty && SignPlacement(locale: LanguageManager.shared.locale).isBesideUnit
    }
    
    private var displayedText: String {
        amount.text.isEmpty ? amount.zero : amount.text
    }
    
    private var currencyName: String {
        LanguageManager.shared.locale.localizedString(forCurrencyCode: currency) ?? currency
    }
    
    private var largestSize: CGFloat {
        min(baseSize, maxSize)
    }
    
    private var lineHeight: CGFloat {
        largestSize * lineScale
    }
    
    private var fontSize: CGFloat {
        let font = UIFont.monospacedDigitSystemFont(ofSize: largestSize, weight: .medium)
        let signWidth = width(of: signText, in: font)
        let unitWidth = width(of: unit, in: font)
        let side = isSignBesideUnit ? signWidth + Metrics.spaceXS + unitWidth : max(signWidth, unitWidth)
        let content = width(of: displayedText, in: font) + side * 2
        let room = (lineWidth - Metrics.spaceXS * 2) * fitShare
        
        guard lineWidth > 0, content > room else { return largestSize }
        return largestSize * room / content
    }
    
    private func width(of text: String, in font: UIFont) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font]).width
    }
    
    private func updateHint() {
        guard hint != nil || !isEditing else { return }
        shownHint = hint
    }
    
    private func editingChanged() {
        if isEditing, !isPad {
            Task { @MainActor in selection = TextSelection(insertionPoint: amount.text.endIndex) }
        } else if !isEditing {
            shownHint = hint
        }
    }
    
    private func sanitize() {
        amount.sanitize(for: currency)
    }
}
