//
//  AppleSignInButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import AuthenticationServices
import SwiftUI

struct AppleSignInButton: View {
    @Environment(\.authorizationController) private var authorizationController
    @State private var isRequesting = false
    
    let title: String
    var isLoading = false
    let onRequest: (ASAuthorizationAppleIDRequest) -> Void
    let onCompletion: (Result<ASAuthorizationAppleIDCredential, any Error>) -> Void
    
    var body: some View {
        Button {
            start()
        } label: {
            face
                .opacity(isLoading ? 0 : 1)
                .overlay {
                    if isLoading {
                        ProgressView()
                            .tint(Color.zazuna.appleLabel)
                    }
                }
        }
        .buttonStyle(AppleButtonStyle())
        .pointerHighlight(.rect(cornerRadius: Metrics.controlRadius))
        .allowsHitTesting(!isLoading)
        .accessibilityLabel(title)
    }
}

// MARK: - Builder
extension AppleSignInButton {
    private var face: some View {
        HStack(spacing: Metrics.controlHeight * Metrics.appleLogoSpacing) {
            Image.system.apple
                .font(.system(size: Metrics.controlHeight * Metrics.appleLogoScale, weight: .medium))
                .accessibilityHidden(true)
            
            Text(title)
                .font(.system(size: Metrics.controlHeight * Metrics.appleTitleScale, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(Metrics.textScale)
        }
        .padding(.horizontal, Metrics.controlHeight * Metrics.appleMarginScale)
    }
}

// MARK: - Logic
extension AppleSignInButton {
    private func start() {
        guard !isRequesting else { return }
        isRequesting = true
        let request = ASAuthorizationAppleIDProvider().createRequest()
        onRequest(request)
        Task {
            defer { isRequesting = false }
            do {
                let result = try await authorizationController.performRequest(request)
                guard case .appleID(let credential) = result else {
                    throw ASAuthorizationError(.unknown)
                }
                onCompletion(.success(credential))
            } catch {
                onCompletion(.failure(error))
            }
        }
    }
}

private struct AppleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        AppleButtonLabel(configuration: configuration)
    }
}

private struct AppleButtonLabel: View {
    @Environment(\.isEnabled) private var isEnabled
    
    let configuration: ButtonStyleConfiguration
    
    var body: some View {
        configuration.label
            .foregroundStyle(Color.zazuna.appleLabel)
            .frame(maxWidth: .infinity, minHeight: Metrics.controlHeight, maxHeight: Metrics.controlHeight)
            .background(Color.zazuna.appleFill, in: .rect(cornerRadius: Metrics.controlRadius))
            .contentShape(.rect(cornerRadius: Metrics.controlRadius))
            .opacity(opacity)
    }
    
    private var opacity: Double {
        if !isEnabled { return Metrics.disabledOpacity }
        return configuration.isPressed ? Metrics.pressedFillOpacity : 1
    }
}
