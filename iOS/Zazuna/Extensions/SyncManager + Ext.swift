//
//  SyncManager + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension SyncManager {
    static let shared: SyncManager = {
        let manager = SyncManager(
            stack: .shared,
            transport: SyncService(),
            settings: SettingsSync.shared,
            isOnline: { NetworkMonitor.shared.isConnected },
            isEditing: { AppRouter.shared.isShowingSheet },
            beginBackground: { BackgroundTaskManager.shared.begin() },
            endBackground: { BackgroundTaskManager.shared.end() }
        )
        
        AppRouter.shared.onSheetsClosed { [weak manager] in
            manager?.sheetsClosed()
        }
        
        manager.onChatsApplied = { [chats = AssistantStore.shared] in
            chats.chatsApplied()
        }
        
        return manager
    }()
}
