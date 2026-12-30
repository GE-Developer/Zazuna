//
//  SettingsView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.openURL) private var openURL
    
    @State private var vm = SettingsViewModel()
    
    var body: some View {
        NavigationStack {
            content
                .navigationTitle(vm.titles.settings)
                .toolbar { toolbar }
                .navigationDestination(isPresented: $vm.isDeveloperShown) {
                    NavigationLazyView(DeveloperView())
                }
                .navigationDestination(item: $vm.page) { page in
                    NavigationLazyView(screen(of: page))
                }
        }
        .barStyle()
        .paywall($vm.paywall)
        .balanceForm($vm.balanceForm)
        .task { await vm.loadOptions() }
    }
}

// MARK: - Builder
extension SettingsView {
    private var content: some View {
        ScrollViewReader { proxy in
            List {
                profile
                premium
                preferences
                customization
                manage
                about
            }
            .listScreenStyle()
            .onAppear { revealData(with: proxy) }
        }
    }
    
    private var profile: some View {
        Section {
            NavigationLink {
                NavigationLazyView(screen(of: .account))
            } label: {
                ProfileCard(greeting: { vm.greeting(at: $0) }, shortGreeting: { vm.shortGreeting(at: $0) }, email: vm.accountText)
            }
            .accessibilityHint(vm.accountHint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private var premium: some View {
        if vm.isPremium {
            Section {
                PremiumRow(title: vm.premiumTitle, value: vm.premiumText)
                    .listRowBackground(PremiumShine(isFaceted: vm.isUltra))
                
                if vm.canManageSubscription {
                    Button(action: { manageSubscription() }) {
                        SettingsRow(title: vm.manageSubscriptionTitle, image: Image.system.manage)
                    }
                    .listRowBackground(Color.zazuna.groupBackground)
                }
                
                if vm.canUpgrade {
                    Button(action: { vm.paywall = .ultra }) {
                        SettingsRow(title: vm.upgradeTitle, image: Image.system.family)
                    }
                    .listRowBackground(Color.zazuna.groupBackground)
                }
            } footer: {
                FormHint(text: vm.premiumFooter)
            }
        } else {
            Section {
                Button(action: { vm.paywall = .general }) {
                    PremiumBanner(title: vm.premiumTitle, message: vm.premiumMessage)
                }
                .listRowBackground(Gradient.accent)
            } footer: {
                FormHint(text: vm.premiumFooter)
            }
        }
    }
    
    private var preferences: some View {
        Section {
            link(vm.currencyTitle, Image.system.currency, vm.currencyCode) { screen(of: .currency) }
            link(vm.entryTitle, Image.system.edit, vm.entryText) { screen(of: .entryCurrency) }
            Toggle(isOn: $vm.isBalanceOn) {
                SettingsRow(title: vm.balanceTitle, image: Image.system.balance)
            }
        } header: {
            SectionTitle(title: vm.preferencesTitle, isSecondary: true)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var customization: some View {
        Section {
            link(vm.appearanceTitle, Image.system.appearance) { screen(of: .appearance) }
            link(vm.languageTitle, Image.system.language, vm.languageText) { screen(of: .language) }
            hapticsToggle
        } header: {
            SectionTitle(title: vm.customizationTitle, isSecondary: true)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var manage: some View {
        Section {
            link(vm.exportTitle, Image.system.share, vm.exportFormat) { screen(of: .export) }
                .id(SettingsPage.data)
            if vm.isImportShown {
                link(vm.importTitle, Image.system.importData) { screen(of: .imports) }
            }
        } header: {
            SectionTitle(title: vm.dataTitle, isSecondary: true)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var about: some View {
        Section {
            ExternalRow(title: vm.rateTitle, image: Image.system.rate, url: AppLink.review.url)
            shareApp
            link(vm.sourcesTitle, Image.system.sources) { DataSourcesView() }
            ExternalRow(title: vm.privacyTitle, image: Image.system.privacy, url: AppLink.privacy.url)
            ExternalRow(title: vm.termsTitle, image: Image.system.terms, url: AppLink.terms.url)
            link(vm.projectTitle, Image.system.project) { screen(of: .about) }
        } header: {
            SectionTitle(title: vm.aboutTitle, isSecondary: true)
        } footer: {
            version
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private var shareApp: some View {
        if let url = vm.appStoreURL {
            ShareLink(item: url) {
                SettingsRow(title: vm.shareTitle, image: Image.system.share)
            }
        }
    }
    
    private var version: some View {
        AppVersion(
            version: vm.versionText,
            isHighlighted: vm.isVersionArmed,
            onLongPress: { vm.armVersion() },
            onTaps: { vm.openDeveloper() }
        )
        .onDisappear { vm.disarmVersion() }
    }
    
    @ViewBuilder
    private var hapticsToggle: some View {
        if vm.hasHaptics {
            Toggle(isOn: $vm.isHapticsOn) {
                SettingsRow(title: vm.hapticsTitle, image: Image.system.haptics)
            }
        }
    }
    
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            CloseButton(title: vm.titles.close)
        }
    }
    
    @ViewBuilder
    private func screen(of page: SettingsPage) -> some View {
        switch page {
        case .account: AccountView()
        case .appearance: AppearanceView()
        case .language: LanguageView()
        case .currency: CurrencyPickerView(selection: $vm.currencyCode)
        case .entryCurrency: CurrencyPickerView(selection: $vm.entryChoice, follow: vm.entryFollow)
        case .data: EmptyView()
        case .imports: ImportView()
        case .export: ExportView()
        case .about: AboutProjectView()
        }
    }
    
    private func link<Destination: View>(
        _ title: String,
        _ image: Image,
        _ value: String = "",
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        NavigationLink {
            NavigationLazyView(destination())
        } label: {
            SettingsRow(title: title, image: image, value: value)
        }
    }
}

// MARK: - Logic
extension SettingsView {
    private func revealData(with proxy: ScrollViewProxy) {
        guard vm.scrollsToData else { return }
        vm.dataRevealed()
        
        Task { @MainActor in
            proxy.scrollTo(SettingsPage.data, anchor: .center)
        }
    }
    
    private func manageSubscription() {
        Task {
            guard await !vm.manageSubscription(), let url = vm.subscriptionsURL else { return }
            openURL(url)
        }
    }
}
