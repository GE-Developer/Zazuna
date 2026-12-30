//
//  SyncFlags.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

@MainActor
final class SyncFlags {
    var isOnline = true
    var isEditing = false
    var resets: [Bool] = []
    var restores = 0
    var restoresAtChatsPull: [Int] = []
    var chatPages = 0
    var isAwakeInBackground = false
    var backgroundRequests = 0
}
