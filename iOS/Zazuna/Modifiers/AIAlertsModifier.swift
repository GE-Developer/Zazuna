//
//  AIAlertsModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AIAlertsModifier<Payload: Decodable & Sendable>: ViewModifier {
    @Environment(\.openURL) private var openURL
    
    @Bindable var runner: AIRunner<Payload>
    
    func body(content: Content) -> some View {
        content
            .alert(runner.alert?.title ?? "", isPresented: isPresented, presenting: runner.alert) { alert in
                actions(for: alert)
            } message: { alert in
                Text(alert.message)
            }
            .onChange(of: runner.alert?.id, initial: true) { playAlertFeedback() }
            .paywall($runner.paywall)
            .aiConsent(runner.consent)
    }
}

// MARK: - Builder
extension AIAlertsModifier {
    @ViewBuilder
    private func actions(for alert: AIAlert) -> some View {
        switch alert.action {
        case .none:
            Button(runner.okTitle, role: .cancel) {}
        case .retry:
            Button(runner.retryTitle, action: { runner.retry() })
            Button(runner.cancelTitle, role: .cancel) {}
        case .settings:
            Button(runner.settingsTitle, action: { openSettings() })
            Button(runner.cancelTitle, role: .cancel) {}
        case .ultra:
            Button(runner.ultraTitle, action: { runner.openUltra() })
            Button(runner.okTitle, role: .cancel) {}
        case .update:
            Button(runner.updateTitle, action: { openStore() })
            Button(runner.laterTitle, role: .cancel) {}
        }
    }
}

// MARK: - Logic
extension AIAlertsModifier {
    private var isPresented: Binding<Bool> {
        Binding(
            get: { runner.alert != nil },
            set: { if !$0 { runner.alert = nil } }
        )
    }
    
    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        openURL(url)
    }
    
    private func openStore() {
        guard let url = runner.storeURL else { return }
        openURL(url)
    }
    
    private func playAlertFeedback() {
        guard let alert = runner.alert else { return }
        HapticsManager.shared.play(alert.feedback)
    }
}

extension View {
    func aiAlerts<Payload: Decodable & Sendable>(_ runner: AIRunner<Payload>) -> some View {
        modifier(AIAlertsModifier(runner: runner))
    }
}
