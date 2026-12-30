//
//  InputFormModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct InputFormModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isFormSaved) private var isFormSaved
    
    @State private var isKeypadActive = false
    @State private var isPickingCurrency = false
    
    @FocusState.Binding var focus: InputField?
    
    let titles: CommonTitles
    let canSave: Bool
    let hasChanges: Bool
    let currency: Binding<String>?
    let save: @MainActor () -> Bool
    let finish: @MainActor () -> Void
    
    func body(content: Content) -> some View {
        content
            .compactTopMargin()
            .listScreenStyle()
            .scrollDismissesKeyboard(.never)
            .gesture(DismissInputGesture(action: { dismissInput() }))
            .environment(\.keypadFocus, $isKeypadActive)
            .environment(\.isPickingCurrency, currency == nil ? nil : $isPickingCurrency)
            .navigationDestination(isPresented: $isPickingCurrency) { currencyPicker }
            .navigationBarBackButtonHidden()
            .safeAreaInset(edge: .bottom, spacing: 0) { bar }
            .toolbar { FormToolbar(titles: titles, canSave: canSave, hasChanges: hasChanges, close: { close() }, save: { submit() }) }
            .protectsChanges(hasChanges)
            .onDisappear { dismissInput() }
    }
}

// MARK: - Builder
extension InputFormModifier {
    private var bar: some View {
        HStack(spacing: Metrics.blockSpacing) {
            doneButton
            Spacer(minLength: 0)
            saveButton
        }
        .controlSize(.large)
        .padding(.horizontal)
        .padding(.top, Metrics.barInset)
        .padding(.bottom, Metrics.keyboardGap)
        .opacity(isEditing ? 1 : 0)
        .allowsHitTesting(isEditing)
        .accessibilityHidden(!isEditing)
        .animation(isEditing ? .enter : .exit, value: isEditing)
    }
    
    @ViewBuilder
    private var currencyPicker: some View {
        if let currency {
            CurrencyPickerView(selection: currency)
        }
    }
    
    private var doneButton: some View {
        Button(action: { dismissInput() }) {
            Text(titles.done)
                .fontWeight(.semibold)
                .foregroundStyle(Color.zazuna.mainText)
        }
        .floatingButtonStyle()
        .tint(Color.zazuna.mainText)
    }
    
    private var saveButton: some View {
        Button(action: { submit() }) {
            Text(titles.save)
                .fontWeight(.semibold)
                .foregroundStyle(canSave ? Color.zazuna.accent : Color.zazuna.secondaryText)
        }
        .floatingButtonStyle()
        .tint(Color.zazuna.accent)
        .disabled(!canSave)
    }
}

// MARK: - Logic
extension InputFormModifier {
    private var isEditing: Bool {
        focus != nil || isKeypadActive
    }
    
    private func dismissInput() {
        focus = nil
        isKeypadActive = false
    }
    
    private func close() {
        dismissInput()
        finish()
    }
    
    private func submit() {
        dismissInput()
        
        if withAnimation(.zazuna(reduceMotion: reduceMotion), { save() }) {
            isFormSaved?.wrappedValue = true
            finish()
        }
    }
}
