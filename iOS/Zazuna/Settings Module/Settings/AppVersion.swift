//
//  AppVersion.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AppVersion: View {
    let version: String
    let isHighlighted: Bool
    let onLongPress: () -> Void
    let onTaps: () -> Void
    
    var body: some View {
        content
            .frame(maxWidth: .infinity)
            .padding(.top, Metrics.spaceS)
            .contentShape(.rect)
            .onLongPressGesture(minimumDuration: 5, perform: onLongPress)
            .onTapGesture(count: 10, perform: onTaps)
    }
}

// MARK: - Builder
extension AppVersion {
    private var content: some View {
        Text(version)
            .font(.footnote)
            .fontDesign(.monospaced)
            .multilineTextAlignment(.center)
            .animation(.feedback) { $0.foregroundStyle(isHighlighted ? Color.zazuna.accent : Color.zazuna.secondaryText) }
    }
}
