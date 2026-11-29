//
//  RowOverflowModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import UIKit

struct RowOverflowModifier: ViewModifier {
    let isEnabled: Bool
    
    func body(content: Content) -> some View {
        content
            .scrollClipDisabled(isEnabled)
            .background {
                if isEnabled {
                    RowOverflowBridge()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
    }
}

// MARK: - Bridge
private struct RowOverflowBridge: UIViewRepresentable {
    func makeUIView(context: Context) -> RowOverflowBridgeView {
        RowOverflowBridgeView()
    }
    
    func updateUIView(_ uiView: RowOverflowBridgeView, context: Context) {
        uiView.releaseRow()
    }
}

// MARK: - Bridge View
private final class RowOverflowBridgeView: UIView {
    private var held: [HeldView] = []
    
    override func didMoveToWindow() {
        super.didMoveToWindow()
        
        if window == nil {
            restoreRow()
        } else {
            releaseRow()
        }
    }
    
    override func didMoveToSuperview() {
        super.didMoveToSuperview()
        releaseRow()
    }
    
    override func willMove(toSuperview newSuperview: UIView?) {
        if newSuperview == nil {
            restoreRow()
        }
        
        super.willMove(toSuperview: newSuperview)
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        releaseRow()
    }
    
    func releaseRow() {
        guard window != nil else { return }
        
        var view = superview
        
        while let current = view, !(current is UIScrollView) {
            hold(current)
            view = current.superview
        }
    }
    
    private func hold(_ view: UIView) {
        guard !held.contains(where: { $0.view === view }) else {
            view.clipsToBounds = false
            return
        }
        
        RowOverflowRegistry.retain(view)
        view.clipsToBounds = false
        
        let observation = view.layer.observe(\.masksToBounds, options: [.new]) { layer, change in
            guard change.newValue == true else { return }
            layer.masksToBounds = false
        }
        
        held.append(HeldView(view: view, id: ObjectIdentifier(view), observation: observation))
    }
    
    private func restoreRow() {
        for item in held {
            item.observation.invalidate()
            
            if let wasClipping = RowOverflowRegistry.release(item.id) {
                item.view?.clipsToBounds = wasClipping
            }
        }
        
        held.removeAll()
    }
}

// MARK: - Held View
private struct HeldView {
    weak var view: UIView?
    let id: ObjectIdentifier
    let observation: NSKeyValueObservation
}

// MARK: - Registry
@MainActor
private enum RowOverflowRegistry {
    private static var holds: [ObjectIdentifier: (count: Int, wasClipping: Bool)] = [:]
    
    static func retain(_ view: UIView) {
        let id = ObjectIdentifier(view)
        let hold = holds[id] ?? (count: 0, wasClipping: view.clipsToBounds)
        holds[id] = (count: hold.count + 1, wasClipping: hold.wasClipping)
    }
    
    static func release(_ id: ObjectIdentifier) -> Bool? {
        guard let hold = holds[id] else { return nil }
        
        guard hold.count > 1 else {
            holds[id] = nil
            return hold.wasClipping
        }
        
        holds[id] = (count: hold.count - 1, wasClipping: hold.wasClipping)
        return nil
    }
}
