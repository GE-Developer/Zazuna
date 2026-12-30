//
//  AssistantManager + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

extension AssistantManager {
    static let shared = AssistantManager(source: AssistantSnapshotSource { [icons = AppIconManager.shared] in icons.current })
}
