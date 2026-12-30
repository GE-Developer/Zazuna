//
//  AIQuota.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AIQuota: Decodable, Sendable, Equatable {
    var plan: String?
    var isEnabled: Bool
    var hasConsent: Bool
    var tasks: [String]
    var quick: AIUsage?
    var imports: AIUsage?
    var chat: AIUsage?
    var money: AIMoney?
    
    enum CodingKeys: String, CodingKey {
        case plan
        case isEnabled = "enabled"
        case hasConsent = "consent"
        case tasks
        case quick
        case imports = "import"
        case chat
        case money
    }
    
    init(plan: String?, isEnabled: Bool, hasConsent: Bool, tasks: [String], quick: AIUsage?, imports: AIUsage? = nil, chat: AIUsage? = nil, money: AIMoney? = nil) {
        self.plan = plan
        self.isEnabled = isEnabled
        self.hasConsent = hasConsent
        self.tasks = tasks
        self.quick = quick
        self.imports = imports
        self.chat = chat
        self.money = money
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        plan = try container.decodeIfPresent(String.self, forKey: .plan)
        isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
        hasConsent = try container.decodeIfPresent(Bool.self, forKey: .hasConsent) ?? false
        tasks = try container.decodeIfPresent([String].self, forKey: .tasks) ?? []
        quick = try? container.decodeIfPresent(AIUsage.self, forKey: .quick)
        imports = try? container.decodeIfPresent(AIUsage.self, forKey: .imports)
        chat = try? container.decodeIfPresent(AIUsage.self, forKey: .chat)
        money = try? container.decodeIfPresent(AIMoney.self, forKey: .money)
    }
}
