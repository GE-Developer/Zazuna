//
//  InputFormModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct InputFormModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var isKeypadActive = false
    @State private var isShowingDiscard = false
    
    @FocusState.Binding var focus: InputField?
    
    let titles: FormTitles
    let canSave: Bool
    let hasChanges: Bool
    let isCloseShown: Bool
    let save: () -> Bool
    let finish: () -> Void
    
    func body(content: Content) -> some View {
        content
            .listScreenStyle()
            .scrollDismissesKeyboard(.never)
            .gesture(DismissInputGesture(action: dismissInput))
            .environment(\.keypadFocus, $isKeypadActive)
            .safeAreaInset(edge: .bottom, spacing: 0) { bar }
            .toolbar { FormToolbar(titles: titles, canSave: canSave, isCloseShown: isCloseShown, close: close, save: submit) }
            .protectsChanges(hasChanges)
            .discardAlert(isPresented: $isShowingDiscard, titles: titles, discard: finish)
            .onDisappear(perform: dismissInput)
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
        .animation(.zazuna(reduceMotion: reduceMotion), value: isEditing)
    }
    
    private var doneButton: some View {
        Button(action: dismissInput) {
            Text(titles.done)
                .fontWeight(.semibold)
                .foregroundStyle(Color.zazuna.mainText)
        }
        .floatingButtonStyle()
        .tint(Color.zazuna.mainText)
    }
    
    private var saveButton: some View {
        Button(action: submit) {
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
        
        if hasChanges {
            isShowingDiscard = true
        } else {
            finish()
        }
    }
    
    private func submit() {
        dismissInput()
        
        if withAnimation(.zazuna(reduceMotion: reduceMotion), save) {
            finish()
        }
    }
}
