//
//  AIManager + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

extension AIManager {
    static let live = makeLive()
    
    private static func makeLive() -> AIManager {
        let store = StoreManager.shared
        let grants = GrantManager.shared
        
        return AIManager(
            client: .assistant,
            refreshPlan: {
                await store.refresh()
                await grants.refresh()
            },
            saveConsent: { try await AIConsentService.save($0) }
        )
    }
}
