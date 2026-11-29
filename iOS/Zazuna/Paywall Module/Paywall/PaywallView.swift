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
        .onChange(of: vm.isPremium) { vm.premiumChanged() }
        .alert(vm.alertMessage, isPresented: $vm.isShowingAlert) {
            Button(vm.okTitle) {}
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
            VStack(spacing: 24) {
                PremiumOrbit()
                header
                benefits
                plans
                    .animation(.zazuna(reduceMotion: reduceMotion), value: vm.isUnavailable)
                links
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
        .scrollIndicators(.never)
        .safeAreaInset(edge: .bottom) { buyBar }
    }
    
    private var header: some View {
        VStack(spacing: 8) {
            Text(vm.title)
                .font(.largeTitle.bold())
                .foregroundStyle(Gradient.premium)
            Text(vm.reason.message)
                .font(.title3)
                .foregroundStyle(Color.zazuna.mainText)
            
            if let yearlyText = vm.yearlyText {
                Text(yearlyText)
                    .font(.subheadline)
                    .foregroundStyle(Color.zazuna.mainText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.zazuna.groupBackground, in: .rect(cornerRadius: 18))
            }
        }
        .multilineTextAlignment(.center)
    }
    
    private var benefits: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(vm.benefits) { benefit in
                PremiumBenefitRow(benefit: benefit)
            }
        }
        .padding(Metrics.cardInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.zazuna.groupBackground, in: .rect(cornerRadius: 24))
    }
    
    @ViewBuilder
    private var plans: some View {
        if vm.isUnavailable {
            unavailable
        } else {
            VStack(spacing: 12) {
                ForEach(vm.shownKinds) { kind in
                    PremiumPlanCard(
                        title: vm.title(for: kind),
                        message: vm.message(for: kind),
                        price: vm.price(of: kind),
                        badge: kind == .lifetime ? vm.lifetimeBadge : nil,
                        isSelected: vm.selection == kind
                    ) {
                        vm.select(kind)
                    }
                }
            }
            .redacted(reason: vm.isLoading ? .placeholder : [])
        }
    }
    
    private var unavailable: some View {
        VStack(spacing: 12) {
            Text(vm.unavailableTitle)
                .foregroundStyle(Color.zazuna.mainText)
                .multilineTextAlignment(.center)
            Button(action: reload) {
                ZStack {
                    Text(vm.retryTitle)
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
            .animation(.zazuna(reduceMotion: reduceMotion), value: vm.isRetrying)
        }
        .padding(Metrics.cardInset)
        .frame(maxWidth: .infinity)
        .background(Color.zazuna.groupBackground, in: .rect(cornerRadius: 24))
    }
    
    private var links: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 20) { linkButtons }
            VStack(spacing: 0) { linkButtons }
        }
    }
    
    @ViewBuilder
    private var linkButtons: some View {
        Button(action: restore) {
            linkLabel(vm.restoreTitle)
        }
        
        link(vm.termsTitle, vm.termsURL)
        link(vm.privacyTitle, vm.privacyURL)
    }
    
    @ViewBuilder
    private var buyBar: some View {
        if !vm.isUnavailable {
            VStack(spacing: 8) {
                PremiumButton(title: vm.buyTitle, isLoading: vm.isPurchasing, action: buy)
                    .disabled(!vm.canBuy)
                Text(vm.buyNote)
                    .font(.caption)
                    .foregroundStyle(Color.zazuna.mainText)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal)
            .padding(.vertical, 12)
            .background(.bar)
        }
    }
    
    private var done: some View {
        VStack(spacing: 16) {
            BrandLogo(size: 120, isHero: true)
            Text(vm.doneTitle)
                .font(.largeTitle.bold())
                .foregroundStyle(Gradient.premium)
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
            CloseButton(title: vm.closeTitle)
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
        Task {
            await vm.retry()
        }
    }
    
    private func closeSoon() async {
        try? await Task.sleep(for: .seconds(2))
        guard !Task.isCancelled else { return }
        dismiss()
    }
}
