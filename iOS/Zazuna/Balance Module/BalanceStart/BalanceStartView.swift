//
//  BalanceStartView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct BalanceStartView: View {
    @State private var vm = BalanceStartViewModel()
    @State private var isKeypadActive = false
    @State private var isPickingCurrency = false
    
    @FocusState private var focus: InputField?
    
    var body: some View {
        NavigationStack {
            content
                .gesture(DismissInputGesture(action: { dismissInput() }))
                .keyboardDone(vm.titles.done, isActive: isEditing) { dismissInput() }
                .navigationDestination(isPresented: $isPickingCurrency) {
                    NavigationLazyView(CurrencyPickerView(selection: $vm.currencyCode))
                }
                .changeErrorAlert(vm.changes)
        }
    }
}

// MARK: - Builder
extension BalanceStartView {
    private var content: some View {
        AuthScreen(isEditing: isEditing) {
            AuthHeader(title: vm.title) {
                TintedSymbol(image: Image.system.balance)
            }
        } content: {
            AmountHero(titles: vm.titles, isNegative: $vm.isNegative, amount: $vm.amount, currency: $vm.currencyCode, focus: $focus)
                .padding(.vertical, Metrics.spaceS)
                .environment(\.keypadFocus, $isKeypadActive)
                .environment(\.isPickingCurrency, $isPickingCurrency)
        } footer: {
            VStack(spacing: Metrics.spaceS) {
                AuthButton(title: vm.continueTitle) {
                    save()
                }
                .disabled(!vm.canContinue)
                
                skipButton
            }
        }
    }
    
    private var skipButton: some View {
        Button(action: { vm.skip() }) {
            Text(vm.skipTitle)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.zazuna.accent)
                .frame(maxWidth: .infinity, minHeight: Metrics.hitTarget)
                .contentShape(.rect)
        }
        .buttonStyle(.pressableText)
    }
}

// MARK: - Logic
extension BalanceStartView {
    private var isEditing: Bool {
        focus != nil || isKeypadActive
    }
    
    private func dismissInput() {
        focus = nil
        isKeypadActive = false
    }
    
    private func save() {
        dismissInput()
        vm.save()
    }
}
