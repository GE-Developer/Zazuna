//
//  SpendStore + Ext.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

extension SpendStore {
    func allSpends() -> [Spend] {
        months.flatMap { spends(inMonthOf: $0) }
    }
    
    func delete(_ spend: Spend) throws {
        try delete(spend) {}
    }
}
