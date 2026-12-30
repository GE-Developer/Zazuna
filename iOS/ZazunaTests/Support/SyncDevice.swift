//
//  SyncDevice.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

@MainActor
enum SyncDevice {
    static func manager(_ stack: CoreDataStack, _ transport: any SyncTransport, flags: SyncFlags, defaults: UserDefaults, clock: TestClock = TestClock()) -> SyncManager {
        let manager = SyncManager(
            stack: stack,
            transport: transport,
            settings: nil,
            defaults: defaults,
            now: { clock.now },
            sleep: { try await clock.sleep(for: $0) },
            isOnline: { flags.isOnline },
            isEditing: { flags.isEditing },
            beginBackground: {
                flags.isAwakeInBackground = true
                flags.backgroundRequests += 1
            },
            endBackground: { flags.isAwakeInBackground = false }
        )
        manager.onReset = { flags.resets.append($0) }
        manager.onRestored = { flags.restores += 1 }
        return manager
    }
    
    static func idle(_ manager: SyncManager) async {
        await until { manager.status != .saving }
    }
}
