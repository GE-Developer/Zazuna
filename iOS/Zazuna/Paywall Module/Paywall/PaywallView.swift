//
//  PaywallView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
    
    @State private var vm: PaywallViewModel
    
    init(reason: PaywallReason) {
        _vm = State(initialValue: PaywallViewModel(reason: reason))
    }
    
    var body: some View {
        NavigationStack {
            content
                .toolbar { toolbar }
                .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        }
        .barStyle()
        .task { await vm.load() }
        .onChange(of: vm.tier) { vm.tierChanged() }
        .alert(vm.alertMessage, isPresented: $vm.isShowingAlert) {
            Button(vm.titles.ok) {}
        }
    }
}

// MARK: - Builder
extension PaywallView {
    private var content: some View {
        ZStack {
            if vm.isDone {
                done
            } else {
                offer
            }
        }
        .background { ScreenBackground(glow: Color.zazuna.premiumGlow, field: .paywall) }
        .animation(.zazuna(reduceMotion: reduceMotion), value: vm.isDone)
    }
    
    private var offer: some View {
        ScrollView {
            VStack(spacing: Metrics.spaceXL) {
                PremiumOrbit()
                header
                choice
                benefits
                links
            }
            .frame(maxWidth: Metrics.authMaxWidth)
            .frame(maxWidth: .infinity)
            .padding(.horizontal)
            .padding(.bottom)
        }
        .scrollIndicators(.never)
        .safeAreaInset(edge: .bottom) { buyBar }
    }
    
    private var header: some View {
        VStack(spacing: Metrics.spaceS) {
            if let title = vm.headerTitle {
                Text(title)
                    .font(.largeTitle.bold())
                    .foregroundStyle(Gradient.accent)
            }
            
            Text(vm.headerMessage)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.zazuna.mainText)
            
            if let yearlyText = vm.yearlyText {
                Text(yearlyText)
                    .font(.subheadline)
                    .foregroundStyle(Color.zazuna.mainText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, Metrics.spaceS)
                    .background(Color.zazuna.groupBackground, in: .rect(cornerRadius: Metrics.controlRadius))
                    .padding(.top, Metrics.spaceXS)
            }
        }
        .multilineTextAlignment(.center)
    }
    
    @ViewBuilder
    private var choice: some View {
        if vm.isUnavailable {
            unavailable
        } else {
            VStack(spacing: Metrics.spaceL) {
                tierPicker
                plans
            }
        }
    }
    
    @ViewBuilder
    private var tierPicker: some View {
        if vm.showsTierPicker {
            VStack(spacing: Metrics.spaceS) {
                SegmentedPicker(title: vm.tierPickerTitle, values: vm.tiers, selection: $vm.selectedTier) { vm.tierTitle($0) }
                summary
            }
        }
    }
    
    private var summary: some View {
        ZStack {
            ForEach(vm.tiers) { tier in
                let isShown = tier == vm.shownTier
                
                Text(vm.summary(for: tier))
                    .font(.subheadline)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .multilineTextAlignment(.center)
                    .animation(.feedback) { $0.opacity(isShown ? 1 : 0) }
                    .accessibilityHidden(!isShown)
            }
        }
    }
    
    private var plans: some View {
        VStack(spacing: Metrics.blockSpacing) {
            ForEach(vm.cards) { card in
                PremiumPlanCard(content: card, isSelected: vm.selection == card.id) {
                    vm.select(card.id)
                }
            }
        }
        .redacted(reason: vm.isLoading ? .placeholder : [])
        .disabled(vm.isLoading)
    }
    
    @ViewBuilder
    private var benefits: some View {
        if vm.shownTier == .ultra {
            UltraBenefitsCard(
                everythingTitle: vm.everythingTitle,
                everythingLabel: vm.everythingLabel,
                familyTitle: vm.familyTitle,
                familyMessage: vm.familyMessage
            )
        } else {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(vm.benefits) { benefit in
                    PremiumBenefitRow(benefit: benefit)
                }
            }
            .padding(Metrics.cardInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.zazuna.groupBackground, in: .rect(cornerRadius: Metrics.cardRadius))
        }
    }
    
    private var unavailable: some View {
        VStack(spacing: Metrics.spaceM) {
            Text(vm.unavailableTitle)
                .foregroundStyle(Color.zazuna.mainText)
                .multilineTextAlignment(.center)
            Button(action: { reload() }) {
                ZStack {
                    Text(vm.titles.retry)
                        .opacity(vm.isRetrying ? 0 : 1)
                    
                    if vm.isRetrying {
                        ProgressView()
                    }
                }
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .tint(Color.zazuna.accent)
            .disabled(vm.isRetrying)
            .animation(.feedback, value: vm.isRetrying)
        }
        .padding(Metrics.cardInset)
        .frame(maxWidth: .infinity)
        .background(Color.zazuna.groupBackground, in: .rect(cornerRadius: Metrics.cardRadius))
    }
    
    private var links: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 20) { linkButtons }
            VStack(spacing: 0) { linkButtons }
        }
    }
    
    @ViewBuilder
    private var linkButtons: some View {
        Button(action: { restore() }) {
            linkLabel(vm.restoreTitle)
        }
        .buttonStyle(.pressableText)
        .disabled(vm.isPurchasing)
        .opacity(vm.isPurchasing ? Metrics.disabledOpacity : 1)
        
        link(vm.termsTitle, vm.termsURL)
        link(vm.privacyTitle, vm.privacyURL)
    }
    
    @ViewBuilder
    private var buyBar: some View {
        if !vm.isUnavailable {
            VStack(spacing: Metrics.spaceS) {
                PremiumButton(
                    title: vm.buyTitle,
                    reserved: vm.buyTitles,
                    isLoading: vm.isPurchasing,
                    isFaceted: vm.shownTier == .ultra,
                    action: { buy() }
                )
                .disabled(!vm.canBuy)
                
                note
            }
            .frame(maxWidth: Metrics.authMaxWidth)
            .frame(maxWidth: .infinity)
            .padding(.horizontal)
            .padding(.vertical, Metrics.spaceM)
            .background(.bar)
        }
    }
    
    private var note: some View {
        ZStack {
            ForEach(vm.buyNotes, id: \.self) { text in
                let isShown = text == vm.buyNote
                
                Text(text)
                    .font(.caption)
                    .foregroundStyle(Color.zazuna.mainText)
                    .multilineTextAlignment(.center)
                    .animation(.feedback) { $0.opacity(isShown ? 1 : 0) }
                    .accessibilityHidden(!isShown)
            }
        }
    }
    
    private var done: some View {
        VStack(spacing: Metrics.spaceL) {
            BrandLogo(size: 120, isHero: true)
            Text(vm.doneTitle)
                .font(.largeTitle.bold())
                .foregroundStyle(Gradient.accent)
            Text(vm.doneMessage)
                .foregroundStyle(Color.zazuna.mainText)
        }
        .multilineTextAlignment(.center)
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await closeSoon() }
    }
    
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            CloseButton(title: vm.titles.close)
        }
    }
    
    @ViewBuilder
    private func link(_ title: String, _ url: URL?) -> some View {
        if let url {
            Link(destination: url) {
                linkLabel(title)
            }
        }
    }
    
    private func linkLabel(_ title: String) -> some View {
        Text(title)
            .font(.footnote)
            .foregroundStyle(Color.zazuna.mainText)
            .multilineTextAlignment(.center)
            .frame(minHeight: Metrics.hitTarget)
            .contentShape(.rect)
    }
}

// MARK: - Logic
extension PaywallView {
    private func buy() {
        Task { await vm.buy() }
    }
    
    private func restore() {
        Task { await vm.restore() }
    }
    
    private func reload() {
        Task { await vm.retry() }
    }
    
    private func closeSoon() async {
        AccessibilityNotification.Announcement(vm.doneTitle).post()
        guard !isVoiceOverOn else { return }
        
        try? await Task.sleep(for: .seconds(2))
        guard !Task.isCancelled else { return }
        dismiss()
    }
}
