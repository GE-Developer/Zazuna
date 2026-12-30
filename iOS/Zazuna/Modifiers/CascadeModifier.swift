//
//  CascadeModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CascadeModifier: ViewModifier {
    @Environment(\.cascade) private var cascade
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var isRevealed = false
    
    func body(content: Content) -> some View {
        content
            .opacity(isHidden ? 0 : 1)
            .offset(y: isHidden && !reduceMotion ? Metrics.cascadeOffset : 0)
            .environment(\.cascadeOpacity, isHidden ? 0 : 1)
            .onAppear { reveal() }
    }
}

// MARK: - Logic
extension CascadeModifier {
    private var isHidden: Bool {
        guard !isRevealed, let cascade else { return false }
        return cascade.clock.isPending(for: cascade.key)
    }
    
    private func reveal() {
        guard !isRevealed else { return }
        
        guard let cascade, let delay = cascade.clock.delay(for: cascade.key) else {
            isRevealed = true
            return
        }
        
        withAnimation(.cascade.delay(delay)) {
            isRevealed = true
        }
    }
}

struct CascadeSourceModifier: ViewModifier {
    let clock: CascadeClock
    let key: AnyHashable
    
    func body(content: Content) -> some View {
        content
            .environment(\.cascade, CascadeContext(clock: clock, key: key))
            .onChange(of: key, initial: true) { clock.begin(key) }
    }
}

struct CascadeFadeModifier: ViewModifier {
    @Environment(\.cascadeOpacity) private var cascadeOpacity
    
    func body(content: Content) -> some View {
        content
            .opacity(cascadeOpacity)
    }
}

extension View {
    func cascadeRow() -> some View {
        modifier(CascadeModifier())
    }
    
    func cascadeFade() -> some View {
        modifier(CascadeFadeModifier())
    }
    
    func cascade(_ clock: CascadeClock, key: some Hashable) -> some View {
        modifier(CascadeSourceModifier(clock: clock, key: AnyHashable(key)))
    }
}
