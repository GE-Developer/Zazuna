//
//  AssistantComposer.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import UIKit

struct AssistantComposer: View {
    @Environment(\.openURL) private var openURL
    
    @FocusState private var isFocused: Bool
    
    @Bindable var vm: AssistantViewModel
    
    private let lines = 1...6
    
    var body: some View {
        content
            .padding(.horizontal, Metrics.listMargin)
            .padding(.vertical, Metrics.barInset)
            .frame(maxWidth: Metrics.chatWidth)
            .frame(maxWidth: .infinity)
            .onChange(of: vm.questionCount) { closeKeyboard() }
            .onChange(of: vm.composer.insertCount) { isFocused = true }
    }
}

// MARK: - Builder
extension AssistantComposer {
    @ViewBuilder
    private var content: some View {
        let hint = vm.composer.hint
        
        if hint.isFull {
            full(hint)
        } else {
            VStack(alignment: .leading, spacing: Metrics.spaceXS) {
                field(hint)
                hintLine(hint)
            }
            .animation(hint.text == nil ? .exit : .enter, value: hint.text)
        }
    }
    
    private func field(_ hint: ComposerHint) -> some View {
        surface {
            HStack(alignment: .bottom, spacing: 0) {
                TextField(vm.placeholder, text: $vm.text, axis: .vertical)
                    .focused($isFocused)
                    .lineLimit(lines)
                    .foregroundStyle(Color.zazuna.mainText)
                    .padding(.leading, Metrics.spaceM)
                    .padding(.vertical, Metrics.rowInset)
                    .onKeyPress(.return, phases: .down) { press in
                        vm.composer.returnPressed(withShift: press.modifiers.contains(.shift))
                        return .ignored
                    }
                    .onChange(of: vm.text) { old, new in vm.textChanged(from: old, to: new) }
                
                sendControl(hint)
            }
        }
    }
    
    private func sendControl(_ hint: ComposerHint) -> some View {
        ZStack {
            if vm.isAnswering {
                button(vm.stopTitle, image: Image.system.stopReading, action: { vm.stop() })
                    .keyboardShortcut(".")
                    .transition(.opacity)
            } else {
                button(vm.sendTitle, image: Image.system.send, action: { vm.send() })
                    .opacity(hint.canSend ? 1 : Metrics.disabledOpacity)
                    .disabled(!hint.canSend)
                    .transition(.opacity)
            }
        }
        .animation(.feedback, value: vm.isAnswering)
    }
    
    private func button(_ title: String, image: Image, action: @escaping @MainActor () -> Void) -> some View {
        Button(action: action) {
            image
                .font(.title2)
                .foregroundStyle(Color.zazuna.accent)
                .frame(width: Metrics.hitTarget, height: Metrics.hitTarget)
                .contentShape(.rect)
        }
        .buttonStyle(.pressable)
        .pointerHighlight(.circle)
        .accessibilityLabel(title)
    }
    
    @ViewBuilder
    private func hintLine(_ hint: ComposerHint) -> some View {
        if let text = hint.text {
            HStack(spacing: Metrics.spaceS) {
                Text(text)
                    .font(.caption)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                
                hintAction(hint)
            }
            .padding(.horizontal, Metrics.spaceXS)
            .transition(.opacity)
        }
    }
    
    @ViewBuilder
    private func hintAction(_ hint: ComposerHint) -> some View {
        if hint.showsUltra {
            hintButton(vm.ultraTitle) { vm.openUltra() }
        } else if hint.showsPremium {
            hintButton(vm.premiumTitle) { vm.openPremium() }
        } else if hint.showsUpdate {
            hintButton(vm.updateTitle) { openStore() }
        }
    }
    
    private func hintButton(_ title: String, action: @escaping @MainActor () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.zazuna.accentStrong)
                .fixedSize()
                .frame(minHeight: Metrics.hitTarget)
                .contentShape(.rect)
        }
        .buttonStyle(.pressableText)
        .pointerHighlight(.capsule)
    }
    
    private func full(_ hint: ComposerHint) -> some View {
        VStack(spacing: Metrics.spaceS) {
            if let text = hint.text {
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .multilineTextAlignment(.center)
            }
            
            Button(action: { vm.newChat() }) {
                Text(vm.newChatTitle)
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: Metrics.hitTarget)
            }
            .prominentButtonStyle()
            .tint(Color.zazuna.accentStrong)
        }
    }
    
    @ViewBuilder
    private func surface<Field: View>(@ViewBuilder _ field: () -> Field) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            field()
                .glassEffect(.regular, in: .rect(cornerRadius: Metrics.controlRadius))
        } else {
            field()
                .background(Color.zazuna.groupBackground, in: .rect(cornerRadius: Metrics.controlRadius))
        }
        #else
        field()
            .background(Color.zazuna.groupBackground, in: .rect(cornerRadius: Metrics.controlRadius))
        #endif
    }
}

// MARK: - Logic
extension AssistantComposer {
    private var isPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }
    
    private func closeKeyboard() {
        guard !isPad else { return }
        isFocused = false
    }
    
    private func openStore() {
        guard let url = vm.storeURL else { return }
        openURL(url)
    }
}
