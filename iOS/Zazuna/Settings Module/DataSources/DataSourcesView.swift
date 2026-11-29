//
//  DataSourcesView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DataSourcesView: View {
    @State private var vm = DataSourcesViewModel()
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Builder
extension DataSourcesView {
    private var content: some View {
        List(vm.sources, rowContent: section)
            .listScreenStyle()
    }
    
    private func section(_ source: DataSource) -> some View {
        Section {
            if source == .exchangeRates {
                SettingsRow(title: vm.dateTitle, image: Image.system.calendar, value: vm.dateText)
            }
            
            ExternalRow(
                title: source.name,
                image: Image.system.link,
                value: source.license,
                url: source.link.url
            )
        } header: {
            SectionTitle(title: source.title, isSecondary: true)
        } footer: {
            Text(source.message)
                .foregroundStyle(Color.zazuna.secondaryText)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}
