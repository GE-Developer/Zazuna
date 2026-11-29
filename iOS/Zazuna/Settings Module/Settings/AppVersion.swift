//
//  AppVersion.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AppVersion: View {
    let name: String
    let version: String
    let isHighlighted: Bool
    let onLongPress: () -> Void
    let onTaps: () -> Void
    
    var body: some View {
        content
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
            .onLongPressGesture(minimumDuration: 5, perform: onLongPress)
            .onTapGesture(count: 10, perform: onTaps)
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Builder
extension AppVersion {
    private var content: some View {
        VStack(spacing: 8) {
            BrandLogo(size: 64)
            
            VStack(spacing: 2) {
                Text(name)
                    .font(.title2.bold())
                    .foregroundStyle(Color.zazuna.mainText)
                Text(version)
                    .font(.footnote)
                    .fontDesign(.monospaced)
                    .animation(.default) { $0.foregroundStyle(isHighlighted ? Color.zazuna.accent : Color.zazuna.secondaryText) }
            }
        }
    }
}
