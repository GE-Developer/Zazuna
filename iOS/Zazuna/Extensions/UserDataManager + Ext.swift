//
//  UserDataManager + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension UserDataManager {
    static let shared: UserDataManager = {
        let profile = ProfileManager.shared
        let sync = SyncManager.shared
        let grants = GrantManager.shared
        let store = StoreManager.shared
        let links = LinkStore.shared
        let importHistory = ImportHistoryStore.shared
        let reminders = ReminderManager.shared
        let widgets = WidgetUpdater.shared
        let assistant = AssistantManager.shared
        let ai = AIManager.shared
        let imports = ImportManager.shared
        
        PreferenceSync.shared.start()
        profile.onChange = { fields in sync.settingsChanged(fields) }
        
        let manager = UserDataManager(
            sync: sync,
            images: .shared,
            hooks: AccountHooks(
                signedIn: { userID in
                    profile.activate(userID: userID)
                    grants.activate()
                    importHistory.load()
                    store.logIn(userID: userID)
                },
                signedOut: {
                    grants.reset()
                    store.forgetUser()
                    ai.reset()
                    imports.startOver()
                    profile.reset()
                },
                clearDevice: {
                    reminders.removeAll()
                    widgets.clear()
                    importHistory.forget()
                },
                eraseHistory: { importHistory.reset() },
                clearAssistant: {
                    assistant.cancelAll()
                    assistant.texts = [:]
                },
                refreshLinks: { await links.refresh() },
                refreshGrants: { await grants.refresh() }
            )
        )
        
        NetworkMonitor.shared.onReconnect { sync.networkRestored() }
        Task { await links.refresh() }
        return manager
    }()
}
