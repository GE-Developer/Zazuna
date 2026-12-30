//
//  AIConsentViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AIConsentViewModel {
    var isPresented = false
    var errorMessage: String?
    
    var title: String {
        L10n("AI.consent.title")
    }
    
    var message: String {
        L10n("AI.consent.message")
    }
    
    var footer: String {
        String(format: L10n("AI.consent.footer"), L10n("Settings.title"), L10n("DataSources.title"))
    }
    
    var privacyTitle: String {
        L10n("About.privacy")
    }
    
    var allowTitle: String {
        L10n("AI.consent.allow")
    }
    
    var laterTitle: String {
        L10n("Sync.Update.later")
    }
    
    var errorTitle: String {
        L10n("Auth.Error.title")
    }
    
    private(set) var isSaving = false
    
    private var isGiven = false
    private var action: (@MainActor () -> Void)?
    
    let uses = AIUse.allCases
    let titles = CommonTitles()
    
    private let ai = AIManager.shared
    private let network = NetworkMonitor.shared
    private let haptics = HapticsManager.shared
    
    func ask(then action: @escaping @MainActor () -> Void) {
        self.action = action
        isGiven = false
        isPresented = true
    }
    
    func allow() async {
        guard !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        
        do {
            try await ai.setConsent(true)
        } catch {
            haptics.play(.error)
            errorMessage = network.isConnected ? L10n("Auth.Error.unknown") : L10n("Auth.Error.network")
            return
        }
        haptics.play(.success)
        isGiven = true
        isPresented = false
    }
    
    func closed() {
        let action = action
        self.action = nil
        guard isGiven else { return }
        isGiven = false
        action?()
    }
}
