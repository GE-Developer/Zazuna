//
//  SettingsButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SettingsButton: View {
    let title: String
    
    private let router = AppRouter.shared
    
    var body: some View {
        Button(action: { router.isShowingSettings = true }) {
            IconLabel(title: title, image: Image.system.settings)
        }
    }
}
