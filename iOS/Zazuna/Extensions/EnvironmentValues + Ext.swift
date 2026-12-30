//
//  EnvironmentValues + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension EnvironmentValues {
    @Entry var isStacked = false
    @Entry var keypadFocus: Binding<Bool> = .constant(false)
    @Entry var isPickingCurrency: Binding<Bool>?
    @Entry var formSaved: (@MainActor () -> Void)?
    @Entry var isSheetContent = false
    @Entry var isMeshPreview = false
    @Entry var cascade: CascadeContext?
    @Entry var cascadeOpacity = 1.0
}
