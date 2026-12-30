//
//  AuthCodeSection.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AuthCodeSection: View {
    @Bindable var code: CodeEntry
    @FocusState.Binding var focus: AuthFieldKind?
    
    let canResend: Bool
    let resend: @MainActor () async -> Void
    
    var body: some View {
        content
            .task { await focusCode() }
            .onChange(of: code.error) { _, error in
                if error != nil, code.text.isEmpty {
                    focus = .code
                }
            }
    }
}

// MARK: - Builder
extension AuthCodeSection {
    private var content: some View {
        VStack(spacing: Metrics.spaceL) {
            AuthCodeField(
                code: $code.text,
                focus: $focus,
                title: code.title,
                hint: code.hint,
                error: code.error
            )
            Button(code.resendTitle) {
                Task {
                    await resend()
                }
            }
            .linkButtonStyle()
            .monospacedDigit()
            .disabled(!canResend)
        }
    }
}

// MARK: - Logic
extension AuthCodeSection {
    private func focusCode() async {
        try? await Task.sleep(for: Metrics.focusDelay)
        focus = .code
    }
}
