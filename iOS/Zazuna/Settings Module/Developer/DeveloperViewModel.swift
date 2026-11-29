//
//  DeveloperViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CryptoKit
import Foundation

@MainActor
@Observable
final class DeveloperViewModel {
    var code = ""
    
    var isPremiumOn: Bool {
        get { purchases.isTestPremium }
        set {
            purchases.isTestPremium = newValue
            haptics.notification(type: .success)
        }
    }
    
    var canUnlock: Bool {
        !code.isEmpty
    }
    
    private(set) var isUnlocked = false
    
    let title = "Developer Mode"
    let notice = "If you have landed on this screen by accident, please leave it. This area is meant only for debugging and internal testing."
    let codePlaceholder = "Code"
    let unlockTitle = "Unlock"
    let lockTitle = "Lock"
    let premiumTitle = "Premium"
    let premiumFooter = "Turns Premium on without a purchase. Purchases keep working as usual."
    
    private let purchases = PurchaseManager.shared
    private let haptics = HapticsManager.shared
    private let codeHash = "a685d286753f90101745a209a8aafa02caf61859913b6d087dd1fc662485c859"
    
    func unlock() {
        guard canUnlock else { return }
        
        let digest = SHA256.hash(data: Data(code.utf8)).map { String(format: "%02x", $0) }.joined()
        code = ""
        
        guard digest == codeHash else {
            haptics.notification(type: .error)
            return
        }
        
        isUnlocked = true
        haptics.notification(type: .success)
    }
    
    func lock() {
        isUnlocked = false
        haptics.notification(type: .success)
    }
}
