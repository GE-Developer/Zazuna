//
//  AboutProjectView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AboutProjectView: View {
    @State private var vm = AboutProjectViewModel()
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Builder
extension AboutProjectView {
    private var content: some View {
        List {
            about
            developers
        }
        .listScreenStyle()
    }
    
    private var about: some View {
        Section {
            Text(vm.description)
                .foregroundStyle(Color.zazuna.mainText)
                .multilineTextAlignment(.leading)
                .padding(.vertical, 4)
        } header: {
            SectionTitle(title: vm.aboutTitle, isSecondary: true)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var developers: some View {
        Section {
            developer
        } header: {
            SectionTitle(title: vm.developersTitle, isSecondary: true)
        } footer: {
            Text(vm.message)
                .foregroundStyle(Color.zazuna.secondaryText)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private var developer: some View {
        if let url = vm.developerURL {
            Link(destination: url) {
                HStack(spacing: 8) {
                    ListRow(height: .avatar) {
                        photo
                    } title: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(vm.developerTitle)
                                .foregroundStyle(Color.zazuna.mainText)
                            
                            Text(vm.developerName)
                                .font(.caption)
                                .foregroundStyle(Color.zazuna.secondaryText)
                        }
                        .multilineTextAlignment(.leading)
                    } value: {}
                    
                    Image.system.external
                        .foregroundStyle(Color.zazuna.secondaryText)
                }
            }
        }
    }
    
    private var photo: some View {
        Image.developer
            .resizable()
            .scaledToFill()
            .frame(width: Metrics.iconSlot, height: Metrics.iconSlot)
            .clipShape(Circle())
            .accessibilityHidden(true)
    }
}
