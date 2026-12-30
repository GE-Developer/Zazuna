//
//  EmptyChatView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct EmptyChatView: View {
    let vm: AssistantViewModel
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension EmptyChatView {
    @ViewBuilder
    private var content: some View {
        greeting
        
        if !vm.starters.isEmpty {
            starters
        }
        
        if !vm.recent.isEmpty {
            recent
        }
    }
    
    private var greeting: some View {
        TimelineView(.everyMinute) { context in
            VStack(spacing: 0) {
                EmptyStateView(isVivid: true, title: vm.greeting(at: context.date))
                
                Text(vm.disclaimer)
                    .font(.footnote)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Metrics.cardInset)
                    .padding(.bottom, Metrics.spaceM)
            }
            .frame(maxWidth: .infinity)
        }
        .clearRow(side: Metrics.listMargin)
    }
    
    private var starters: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(vm.starters.enumerated()), id: \.element.id) { index, starter in
                if index > 0 {
                    Divider()
                        .padding(.leading, Metrics.cardInset)
                }
                
                StarterButton(title: starter.title, action: { vm.start(starter) })
                    .disabled(!vm.isEnabled(starter))
            }
        }
        .cardSurface()
        .clearRow(top: Metrics.spaceS, side: Metrics.listMargin)
    }
    
    private var recent: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(vm.recentTitle)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.zazuna.secondaryText)
                .padding(.horizontal, Metrics.cardInset)
                .padding(.top, Metrics.spaceM)
                .accessibilityAddTraits(.isHeader)
            
            ForEach(Array(vm.recent.enumerated()), id: \.element.id) { index, row in
                if index > 0 {
                    Divider()
                        .padding(.leading, Metrics.cardInset)
                }
                
                Button(action: { vm.openChat(row.id) }) {
                    ChatRow(item: row)
                        .rowPadding()
                        .contentShape(.rect)
                }
                .buttonStyle(.pressableWide)
                .pointerHighlight(.rect)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .clearRow(top: Metrics.spaceL, side: Metrics.listMargin)
    }
}
