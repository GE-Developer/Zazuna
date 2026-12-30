//
//  AIAccess.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct AIAccess: Sendable {
    let isPremium: Bool
    let isGiftActive: Bool
    let isUpdateRequired: Bool
    let quota: AIQuota?
    
    func availability(for task: String) -> AIAvailability {
        guard isPremium else { return .paywall }
        guard !isUpdateRequired else { return .updateRequired }
        guard let quota else { return isGiftActive ? .hidden : .ready(nil) }
        let usage = usage(of: task, in: quota)
        guard Self.neededTasks(for: task).allSatisfy({ quota.tasks.contains($0) }), usage?.limit != 0 else { return .hidden }
        guard quota.isEnabled else { return .unavailable }
        if Self.isFollowUp(task) {
            return quota.money?.isAvailable == false ? .resting(quota.money?.resetsAt) : ready(nil, in: quota)
        }
        guard let usage else { return ready(nil, in: quota) }
        if quota.money?.isAvailable == false { return .resting(quota.money?.resetsAt) }
        return usage.left > 0 ? ready(usage, in: quota) : .exhausted(usage, plan: quota.plan)
    }
    
    func isShown(_ task: String, remembered: Bool) -> Bool {
        guard isPremium, isGiftActive, !isUpdateRequired, quota == nil else { return availability(for: task) != .hidden }
        return remembered
    }
    
    private func ready(_ usage: AIUsage?, in quota: AIQuota) -> AIAvailability {
        quota.hasConsent ? .ready(usage) : .needsConsent
    }
    
    private func usage(of task: String, in quota: AIQuota) -> AIUsage? {
        switch Self.group(of: task) {
        case "import": quota.imports
        case "chat": quota.chat
        default: quota.quick
        }
    }
    
    private static func isFollowUp(_ task: String) -> Bool {
        task == AITask.importPart.rawValue || task == AITask.chatAnswer.rawValue
    }
    
    private static func group(of task: String) -> String {
        switch task {
        case AITask.importProbe.rawValue, AITask.importPart.rawValue: "import"
        case AITask.chat.rawValue, AITask.chatAnswer.rawValue: "chat"
        default: "quick"
        }
    }
    
    private static func neededTasks(for task: String) -> [String] {
        switch task {
        case AITask.importProbe.rawValue, AITask.importPart.rawValue: [AITask.importProbe.rawValue, AITask.importPart.rawValue]
        case AITask.chat.rawValue, AITask.chatAnswer.rawValue: [AITask.chat.rawValue, AITask.chatAnswer.rawValue]
        default: [task]
        }
    }
}
