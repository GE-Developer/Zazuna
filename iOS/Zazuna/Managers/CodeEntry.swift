//
//  CodeEntry.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class CodeEntry {
    @ObservationIgnored var onEdit: (() -> Void)?
    
    var text = "" {
        didSet {
            let normalized = AuthValidator.normalizedCode(text)
            if normalized != text {
                text = normalized
            } else if !text.isEmpty {
                error = nil
                onEdit?()
            }
        }
    }
    
    var isComplete: Bool {
        AuthValidator.isValidCode(text)
    }
    
    var canResend: Bool {
        timer.isReady
    }
    
    var resendTitle: String {
        timer.isReady ? L10n("Auth.Verify.resend") : L10n("Auth.Verify.resendIn \(timer.secondsLeft)")
    }
    
    private(set) var error: String?
    private(set) var hint: String?
    private(set) var sentCount = 0
    
    private var hasStarted = false
    
    let title = L10n("Auth.code")
    
    private let timer = ResendTimer()
    
    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        timer.start()
    }
    
    func waitAgain() {
        timer.start()
    }
    
    func resent() {
        timer.start()
        sentCount += 1
        text = ""
        error = nil
        hint = L10n("Auth.Code.resent")
    }
    
    func hideHint() {
        hint = nil
    }
    
    func reject(_ message: String) {
        text = ""
        error = message
    }
}
