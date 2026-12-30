//
//  CategoryRecency.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct CategoryRecency {
    let latestUse: [UUID: Date]
    
    private let limit = 4
    private let minimumCount = 6
    
    init(uses: [(categoryID: UUID?, date: Date)]) {
        var latest: [UUID: Date] = [:]
        
        for use in uses {
            guard let id = use.categoryID else { continue }
            
            if let known = latest[id], known >= use.date { continue }
            latest[id] = use.date
        }
        
        latestUse = latest
    }
    
    func ordered(_ categories: [PaymentCategory]) -> [PaymentCategory] {
        guard categories.count >= minimumCount else { return categories }
        
        let used = categories.enumerated().compactMap { index, category in
            latestUse[category.id].map { (index: index, date: $0, id: category.id) }
        }
        let recentIDs = used
            .sorted { $0.date == $1.date ? $0.index < $1.index : $0.date > $1.date }
            .prefix(limit)
            .map(\.id)
        let recent = recentIDs.compactMap { id in categories.first { $0.id == id } }
        return recent + categories.filter { !recentIDs.contains($0.id) }
    }
}
