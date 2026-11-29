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
            .scrollDismissesKeyboard(.immediately)
            .gesture(DismissInputGesture(action: dismissInput))
            .environment(\.keypadFocus, $isKeypadActive)
            .safeAreaInset(edge: .bottom, spacing: 0) { bar }
            .toolbar { FormToolbar(titles: titles, canSave: canSave, isCloseShown: isCloseShown, close: close, save: submit, done: dismissInput, isEditing: focus != nil) }
            .protectsChanges(hasChanges)
            .discardAlert(isPresented: $isShowingDiscard, titles: titles, discard: finish)
            .onDisappear(perform: dismissInput)
    }
}

// MARK: - Builder
extension InputFormModifier {
    private var bar: some View {
        VStack(spacing: 0) {
            if isKeypadActive {
                HStack(spacing: 12) {
                    doneButton
                    Spacer(minLength: 0)
                    saveButton
                }
                .padding(.horizontal)
                .padding(.vertical, Metrics.barInset)
                .background(.bar)
                .transition(.opacity)
            }
        }
        .animation(.zazuna(reduceMotion: reduceMotion), value: isKeypadActive)
    }
    
    private var doneButton: some View {
        Button(action: dismissInput) {
            Text(titles.done)
                .fontWeight(.semibold)
                .foregroundStyle(Color.zazuna.mainText)
                .frame(minHeight: Metrics.hitTarget)
        }
    }
    
    private var saveButton: some View {
        Button(action: submit) {
            Text(titles.save)
                .fontWeight(.semibold)
                .padding(.horizontal, 8)
        }
        .prominentButtonStyle()
        .tint(Color.zazuna.accent)
        .disabled(!canSave)
    }
}

// MARK: - Logic
extension InputFormModifier {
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
