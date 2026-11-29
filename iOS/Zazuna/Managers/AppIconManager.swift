//
//  AppIconManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import UIKit

@MainActor
@Observable
final class AppIconManager {
    private(set) var current = AppIconManager.installedIcon
    private(set) var isChanging = false
    
    private static var installedIcon: AppIcon {
        let name = UIApplication.shared.alternateIconName
        return AppIcon.allCases.first { $0.alternateName == name } ?? .light
    }
    
    static let shared = AppIconManager()
    
    private let purchases = PurchaseManager.shared
    private let resetDelay = Duration.milliseconds(600)
    
    private init() {}
    
    func select(_ icon: AppIcon) async {
        guard !isChanging, icon != current, UIApplication.shared.supportsAlternateIcons else { return }
        
        isChanging = true
        current = icon
        try? await UIApplication.shared.setAlternateIconName(icon.alternateName)
        current = Self.installedIcon
        isChanging = false
    }
    
    func resetIfNeeded() async {
        guard !purchases.isPremium, current.isPremium else { return }
        
        try? await Task.sleep(for: resetDelay)
        guard !Task.isCancelled, !purchases.isPremium else { return }
        await select(.light)
    }
}
