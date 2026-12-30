//
//  AppTheme + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension AppTheme {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
