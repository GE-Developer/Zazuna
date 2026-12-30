//
//  CoreDataStack + Ext.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

extension CoreDataStack {
    func parkedCount() throws -> Int {
        try SyncOutbox(context: context).parked().count
    }
}
