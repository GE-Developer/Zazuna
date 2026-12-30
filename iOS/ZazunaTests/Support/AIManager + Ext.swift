//
//  AIManager + Ext.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

extension AIManager {
    static let live = AIManager(client: .silent, purchases: Fixture.purchases(), categories: CategoryStore(stack: memoryStack()), defaults: TestPlace.defaults(), refreshPlan: {}, saveConsent: { _ in })
}

extension AIClient {
    static let silent = AIClient(
        endpoint: URL(string: "https://example.invalid/functions/v1/ai")!,
        apiKey: "key",
        token: { _ in throw URLError(.notConnectedToInternet) },
        sleep: { _ in }
    )
}
