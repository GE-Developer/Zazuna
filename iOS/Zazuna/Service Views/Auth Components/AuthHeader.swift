//
//  AuthHeader.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AuthHeader<Artwork: View>: View {
    let title: String
    var message: String?
    var detail: String?
    @ViewBuilder let artwork: Artwork
    
    var body: some View {
        content
    }
}

extension AuthHeader where Artwork == EmptyView {
    init(title: String, message: String?, detail: String? = nil) {
        self.init(title: title, message: message, detail: detail) {
            EmptyView()
        }
    }
}

// MARK: - Builder
extension AuthHeader {
    private var content: some View {
        VStack(spacing: Metrics.spaceL) {
            artwork
            Text(title)
                .font(.largeTitle.weight(.semibold))
                .foregroundStyle(Color.zazuna.mainText)
                .accessibilityAddTraits(.isHeader)
            if message != nil || detail != nil {
                messageBlock
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
    
    private var messageBlock: some View {
        VStack(spacing: Metrics.spaceXXS) {
            if let message {
                Text(message)
                    .foregroundStyle(Color.zazuna.secondaryText)
            }
            if let detail {
                Text(detail)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.zazuna.mainText)
                    .lineLimit(1)
                    .minimumScaleFactor(Metrics.captionScale)
                    .truncationMode(.middle)
            }
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}
