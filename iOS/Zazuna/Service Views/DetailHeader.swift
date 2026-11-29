//
//  DetailHeader.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DetailHeader<Icon: View>: View {
    let title: String
    var status: String?
    var statusColor = Color.zazuna.info
    var titleLines = 3
    
    @ViewBuilder let icon: Icon
    
    var body: some View {
        content
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.zazuna.clear)
    }
}

// MARK: - Builder
extension DetailHeader {
    private var content: some View {
        VStack(spacing: Metrics.blockSpacing) {
            icon
            Text(title)
                .font(.title.bold())
                .multilineTextAlignment(.center)
                .lineLimit(titleLines)
                .foregroundStyle(Color.zazuna.mainText)
                .accessibilityAddTraits(.isHeader)
            
            if let status {
                statusLabel(status)
            }
        }
    }
    
    private func statusLabel(_ status: String) -> some View {
        Text(status)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(statusColor)
            .fitsOneLine()
            .capsuleBackground()
    }
}
