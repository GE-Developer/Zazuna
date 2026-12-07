//
//  AppVersion.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AppVersion: View {
    let greeting: @MainActor (Date) -> String
    let shortGreeting: @MainActor (Date) -> String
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
                TimelineView(.everyMinute) { context in
                    greetingTitle(greeting(context.date), short: shortGreeting(context.date))
                }
                Text(version)
                    .font(.footnote)
                    .fontDesign(.monospaced)
                    .animation(.default) { $0.foregroundStyle(isHighlighted ? Color.zazuna.accent : Color.zazuna.secondaryText) }
            }
        }
    }
    
    private func greetingTitle(_ text: String, short: String) -> some View {
        ViewThatFits(in: .horizontal) {
            ZStack {
                title(wordPerLine(text), lineLimit: nil)
                    .fixedSize()
                    .frame(height: 0)
                    .hidden()
                title(text)
                    .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity)
            }
            title(short)
        }
    }
    
    private func title(_ text: String, lineLimit: Int? = 2) -> some View {
        Text(text)
            .font(.title2.bold())
            .foregroundStyle(Color.zazuna.mainText)
            .multilineTextAlignment(.center)
            .lineLimit(lineLimit)
            .minimumScaleFactor(Metrics.textScale)
    }
}

// MARK: - Logic
extension AppVersion {
    private func wordPerLine(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: "\n")
    }
}
