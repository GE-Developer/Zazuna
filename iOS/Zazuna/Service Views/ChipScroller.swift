//
//  ChipScroller.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

enum ChipEdge {
    case list
    case card
}

struct ChipScroller<Chips: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    
    @State private var revealedDirection: LayoutDirection?
    
    let edge: ChipEdge
    var spacing = Metrics.spaceS
    var items: [AnyHashable] = []
    var selected: AnyHashable?
    
    @ViewBuilder let chips: Chips
    
    var body: some View {
        ScrollViewReader { content($0) }
            .id(layoutDirection)
    }
}

// MARK: - Builder
extension ChipScroller {
    private func content(_ proxy: ScrollViewProxy) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: spacing) {
                chips
            }
            .padding(.horizontal, bleed)
        }
        .scrollIndicators(.never)
        .defaultScrollAnchor(.leading, for: .alignment)
        .contentMargins(0, for: .scrollContent)
        .rowOverflow(isEnabled: edge == .list)
        .padding(.horizontal, -bleed)
        .onAppear { revealOnAppear(with: proxy) }
        .onChange(of: items) { reveal(selected ?? items.first, with: proxy, animation: .zazuna(reduceMotion: reduceMotion)) }
        .onChange(of: selected) { reveal(selected, with: proxy, anchor: nil, animation: .zazuna(reduceMotion: reduceMotion)) }
    }
}

// MARK: - Logic
extension ChipScroller {
    private var bleed: CGFloat {
        switch edge {
        case .list: Metrics.listMargin
        case .card: Metrics.chipBleed
        }
    }
    
    private func revealOnAppear(with proxy: ScrollViewProxy) {
        guard revealedDirection != layoutDirection else { return }
        
        revealedDirection = layoutDirection
        reveal(selected, with: proxy, animation: nil)
    }
    
    private func reveal(_ id: AnyHashable?, with proxy: ScrollViewProxy, anchor: UnitPoint? = .center, animation: Animation?) {
        guard let id else { return }
        
        proxy.reveal(id, anchor: anchor, animation: animation)
    }
}
