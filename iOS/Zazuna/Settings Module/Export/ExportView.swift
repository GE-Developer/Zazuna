//
//  ExportView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ExportView: View {
    @State private var vm = ExportViewModel()
    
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
        IntroSection(image: Image.system.table, message: vm.message)
    }
    
    private var sections: some View {
        Section {
            ForEach(ExportSection.allCases) { section in
                Toggle(isOn: binding(for: section)) {
                    RowTitles(title: vm.title(of: section), subtitle: vm.subtitle(of: section), subtitleFont: .footnote, lines: nil)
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
                .clearRow()
        }
    }
    
    private var shareButton: some View {
        Group {
            if vm.isPremium {
                ShareLink(items: vm.files, preview: { SharePreview($0.name) }) {
                    shareLabel(image: Image.system.share)
                }
            } else {
                Button(action: { vm.unlock() }) {
                    shareLabel(image: Image.system.lock)
                }
            }
        }
        .prominentButtonStyle()
        .tint(Color.zazuna.accent)
        .disabled(!vm.canShare)
    }
    
    private func shareLabel(image: Image) -> some View {
        IconLabel(title: vm.shareTitle, image: image)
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
