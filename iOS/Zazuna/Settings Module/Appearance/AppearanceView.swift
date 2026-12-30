//
//  AppearanceView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AppearanceView: View {
    @Environment(\.colorSchemeContrast) private var contrast
    
    @State private var vm = AppearanceViewModel()
    
    private let columns = Array(repeating: GridItem(.flexible()), count: 4)
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .paywall($vm.paywall)
            .environment(\.isMeshPreview, true)
    }
}

// MARK: - Builder
extension AppearanceView {
    private var content: some View {
        List {
            icons
            themes
            accents
            animation
        }
        .listScreenStyle(glow: Color.zazuna.glow)
    }
    
    private var icons: some View {
        Section {
            ForEach(vm.icons) { icon in
                SelectionRow(
                    title: icon.title,
                    isSelected: vm.isSelected(icon),
                    isLocked: vm.isLocked(icon)
                ) {
                    vm.select(icon)
                } icon: {
                    Image.appIcon(icon)
                        .resizable()
                        .frame(width: Metrics.iconSlot, height: Metrics.iconSlot)
                        .clipShape(.rect(cornerRadius: Metrics.iconSlot * 0.225, style: .continuous))
                        .accessibilityHidden(true)
                }
            }
        } header: {
            SectionTitle(title: vm.iconTitle)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var themes: some View {
        Section {
            ForEach(vm.themes) { theme in
                SelectionRow(
                    title: theme.title,
                    isSelected: vm.isSelected(theme)
                ) {
                    vm.select(theme)
                } icon: {
                    Image.system.theme(theme)
                        .imageScale(.large)
                        .foregroundStyle(Color.zazuna.mainText)
                }
            }
        } header: {
            SectionTitle(title: vm.themeTitle)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var accents: some View {
        Section {
            LazyVGrid(columns: columns, spacing: Metrics.spaceL) {
                ForEach(vm.accents) { accent in
                    AccentSwatch(accent: accent, isSelected: vm.isSelected(accent)) {
                        vm.select(accent)
                    }
                }
            }
            .padding(.vertical, Metrics.spaceS)
        } header: {
            SectionTitle(title: vm.accentTitle)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var animation: some View {
        Section {
            Toggle(vm.animationTitle, isOn: $vm.isBackgroundAnimated)
                .rowHeight(.line)
            pattern
        } footer: {
            Text(vm.animationFooter(isContrast: contrast != .standard))
                .foregroundStyle(Color.zazuna.mainText)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var pattern: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceS) {
            HStack {
                Text(vm.patternTitle)
                
                Spacer(minLength: Metrics.spaceS)
                
                Text(vm.patternValue)
                    .monospacedDigit()
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .fitsOneLine()
            }
            .accessibilityHidden(true)
            
            Slider(value: $vm.backgroundIntensity, in: 0...1, step: 0.1)
                .tint(Color.zazuna.accent)
                .accessibilityLabel(vm.patternTitle)
                .accessibilityValue(vm.patternValue)
        }
        .padding(.vertical, Metrics.spaceXS)
        .disabled(contrast != .standard)
    }
}
