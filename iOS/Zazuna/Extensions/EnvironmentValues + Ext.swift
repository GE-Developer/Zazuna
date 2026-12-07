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
    @Entry var isSheetContent = false
}
