//
//  ShareChart.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Accessibility
import SwiftUI

struct ShareChart: View {
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var colorScheme
    
    let shares: [CostShare]
    let focus: ShareFocus
    
    private let barHitInset: CGFloat = 8
    private let chipHeight: CGFloat = 30
    private let chipHitInset: CGFloat = 7
    private let chipSpacing: CGFloat = 6
    private let dotSize: CGFloat = 8
    private let markSize: CGFloat = 10
    
    var body: some View {
        VStack(spacing: Metrics.spaceS) {
            bar
            legend
        }
        .allowsHitTesting(isInteractive)
    }
}

// MARK: - Builder
extension ShareChart {
    private var bar: some View {
        ShareBar(shares: shares, hitInset: barHitInset) { segment($0) }
    }
    
    private var legend: some View {
        ChipScroller(edge: .list, spacing: chipSpacing) {
            ForEach(shares) { chip($0) }
        }
        .id(shares.map(\.id))
        .frame(height: chipHeight + chipHitInset * 2)
        .padding(.vertical, -chipHitInset)
    }
    
    private func segment(_ share: CostShare) -> some View {
        Button(action: { select(share) }) {
            Rectangle()
                .fill(Color.zazuna.share(share.color))
                .animation(.feedback) { $0.opacity(isDimmed(share) ? segmentDimming : 1) }
        }
        .buttonStyle(.pressableText)
    }
    
    private func chip(_ share: CostShare) -> some View {
        Button(action: { select(share) }) {
            chipLabel(share)
        }
        .buttonStyle(.pressable)
        .pointerHighlight(.capsule)
        .animation(.feedback) { $0.opacity(isDimmed(share) ? chipDimming : 1) }
        .accessibilityLabel(share.title)
        .accessibilityValue(focus.value(of: share))
        .accessibilityHint(isInteractive ? focus.hint(for: share) : "")
        .accessibilityAddTraits(isSelected(share) ? .isSelected : [])
        .accessibilityRemoveTraits(isInteractive ? [] : .isButton)
    }
    
    private func chipLabel(_ share: CostShare) -> some View {
        HStack(spacing: 6) {
            mark(of: share)
            
            Text(share.title)
                .fitsOneLine()
        }
        .font(.footnote.weight(.medium))
        .foregroundStyle(Color.zazuna.mainText)
        .padding(.leading, 10)
        .padding(.trailing, 11)
        .frame(height: chipHeight)
        .animation(.feedback) { $0.background(chipBackground(of: share), in: .capsule) }
        .padding(.vertical, chipHitInset)
        .contentShape(.rect)
    }
    
    private func mark(of share: CostShare) -> some View {
        ZStack {
            ShareDot(color: share.color, size: dotSize)
                .animation(.feedback) { $0.opacity(isSelected(share) ? 0 : 1) }
            
            Image.system.close
                .font(.caption2.weight(.bold))
                .foregroundStyle(Color.zazuna.secondaryText)
                .animation(.feedback) { $0.opacity(isSelected(share) ? 1 : 0) }
        }
        .frame(width: markSize, height: markSize)
    }
}

// MARK: - Logic
extension ShareChart {
    private var selected: CostShare? {
        focus.share(in: shares)
    }
    
    private var isInteractive: Bool {
        shares.count > 1
    }
    
    private var isContrasted: Bool {
        contrast == .increased
    }
    
    private var segmentDimming: Double {
        isContrasted ? Metrics.contrastDimming : Metrics.markDimming
    }
    
    private var chipDimming: Double {
        isContrasted ? Metrics.contrastDimming : Metrics.labelDimming
    }
    
    private func isSelected(_ share: CostShare) -> Bool {
        selected?.id == share.id
    }
    
    private func isDimmed(_ share: CostShare) -> Bool {
        selected.map { $0.id != share.id } ?? false
    }
    
    private func chipBackground(of share: CostShare) -> Color {
        isSelected(share) ? Color.zazuna.selection(share.color, isDark: colorScheme == .dark) : Color.zazuna.groupBackground
    }
    
    private func select(_ share: CostShare) {
        guard isInteractive else { return }
        
        focus.toggle(share)
        
        AccessibilityNotification.Announcement(focus.announcement(in: shares)).post()
    }
}
