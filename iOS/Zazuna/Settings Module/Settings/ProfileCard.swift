//
//  ProfileCard.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ProfileCard: View {
    let greeting: @MainActor (Date) -> String
    let shortGreeting: @MainActor (Date) -> String
    let email: String
    
    private let logoSize: CGFloat = 56
    
    var body: some View {
        content
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Builder
extension ProfileCard {
    private var content: some View {
        HStack(spacing: Metrics.spaceM) {
            BrandLogo(size: logoSize)
            
            VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
                TimelineView(.everyMinute) { context in
                    greetingTitle(greeting(context.date), short: shortGreeting(context.date))
                }
                
                if !email.isEmpty {
                    Text(email)
                        .font(.subheadline)
                        .foregroundStyle(Color.zazuna.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(Metrics.captionScale)
                        .truncationMode(.middle)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, Metrics.spaceXS)
    }
    
    private func greetingTitle(_ text: String, short: String) -> some View {
        ViewThatFits(in: .horizontal) {
            ZStack(alignment: .leading) {
                title(wordPerLine(text), lineLimit: nil)
                    .fixedSize()
                    .frame(height: 0)
                    .hidden()
                title(text)
                    .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .leading)
            }
            title(short)
        }
    }
    
    private func title(_ text: String, lineLimit: Int? = 2) -> some View {
        Text(text)
            .font(.title3.weight(.semibold))
            .foregroundStyle(Color.zazuna.mainText)
            .multilineTextAlignment(.leading)
            .lineLimit(lineLimit)
            .minimumScaleFactor(Metrics.textScale)
    }
}

// MARK: - Logic
extension ProfileCard {
    private func wordPerLine(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: "\n")
    }
}
