//
//  ScrollViewProxy + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension ScrollViewProxy {
    @MainActor
    func reveal(_ id: some Hashable, anchor: UnitPoint?, animation: Animation?) {
        Task { @MainActor in
            withAnimation(animation) { scrollTo(id, anchor: anchor) }
        }
    }
}
