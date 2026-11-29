//
//  SearchOnDemandModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SearchOnDemandModifier: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    @Binding var isShown: Bool
    @Binding var text: String
    @Binding var isPresented: Bool
    
    let prompt: String
    
    private let presentationDelay = Duration.milliseconds(250)
    
    func body(content: Content) -> some View {
        searchable(content)
            .task(id: isShown) { await present() }
            .onChange(of: isPresented) { hideIfIdle() }
            .onChange(of: horizontalSizeClass) { isShown = false }
    }
}

// MARK: - Builder
extension SearchOnDemandModifier {
    @ViewBuilder
    private func searchable(_ content: Content) -> some View {
        if horizontalSizeClass == .regular {
            content
                .searchable(text: $text, isPresented: $isPresented, placement: .toolbar, prompt: prompt)
        } else if isShown || !text.isEmpty {
            content
                .drawerSearch(text: $text, isPresented: $isPresented, prompt: prompt)
        } else {
            content
        }
    }
}

// MARK: - Logic
extension SearchOnDemandModifier {
    private func present() async {
        guard isShown, !isPresented else { return }
        guard (try? await Task.sleep(for: presentationDelay)) != nil else { return }
        
        isPresented = true
    }
    
    private func hideIfIdle() {
        guard !isPresented, text.isEmpty else { return }
        isShown = false
    }
}
