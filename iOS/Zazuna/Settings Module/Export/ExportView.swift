//
//  ExportView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ExportView: View {
    @State private var vm = ExportViewModel()
    
    private let iconSize: CGFloat = 52
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .paywall($vm.paywall)
    }
}

// MARK: - Builder
extension ExportView {
    private var content: some View {
        List {
            intro
            sections
            files
            share
        }
        .listScreenStyle()
    }
    
    private var intro: some View {
        Section {
            VStack(spacing: 12) {
                Image.system.table
                    .font(.title2)
                    .foregroundStyle(Color.zazuna.accent)
                    .frame(width: iconSize, height: iconSize)
                    .background(Color.zazuna.groupBackground, in: .rect(cornerRadius: 14))
                    .accessibilityHidden(true)
                
                Text(vm.message)
                    .font(.subheadline)
                    .foregroundStyle(Color.zazuna.mainText)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.zazuna.clear)
        }
    }
    
    private var sections: some View {
        Section {
            ForEach(ExportSection.allCases) { section in
                Toggle(isOn: binding(for: section)) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.title(of: section))
                            .foregroundStyle(Color.zazuna.mainText)
                        Text(vm.subtitle(of: section))
                            .font(.footnote)
                            .foregroundStyle(Color.zazuna.secondaryText)
                    }
                    .multilineTextAlignment(.leading)
                }
                .disabled(!vm.isAvailable(section))
                .rowHeight(.message)
            }
        } header: {
            SectionTitle(title: vm.sectionsTitle, isSecondary: true)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private var files: some View {
        let items = vm.fileItems
        
        if !items.isEmpty {
            Section {
                ForEach(items) { item in
                    ListRow(height: .line) {
                        EmptyView()
                    } title: {
                        Text(item.name)
                            .font(.footnote)
                            .foregroundStyle(Color.zazuna.mainText)
                            .fitsOneLine()
                            .truncationMode(.middle)
                    } value: {
                        Text(item.count, format: .number)
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(Color.zazuna.secondaryText)
                    }
                }
            } header: {
                SectionTitle(title: vm.filesTitle, isSecondary: true)
            }
            .listRowBackground(Color.zazuna.groupBackground)
        }
    }
    
    private var share: some View {
        Section {
            shareButton
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.zazuna.clear)
        }
    }
    
    private var shareButton: some View {
        Group {
            if vm.isPremium {
                ShareLink(items: vm.files, preview: { SharePreview($0.name) }) {
                    shareLabel(image: Image.system.share)
                }
            } else {
                Button(action: vm.unlock) {
                    shareLabel(image: Image.system.lock)
                }
            }
        }
        .prominentButtonStyle()
        .tint(Color.zazuna.accent)
        .disabled(!vm.canShare)
    }
    
    private func shareLabel(image: Image) -> some View {
        Label {
            Text(vm.shareTitle)
        } icon: {
            image
        }
        .font(.headline)
        .frame(maxWidth: .infinity, minHeight: Metrics.hitTarget)
    }
}

// MARK: - Logic
extension ExportView {
    private func binding(for section: ExportSection) -> Binding<Bool> {
        Binding(get: { vm.isOn(section) }, set: { vm.set(section, isOn: $0) })
    }
}
