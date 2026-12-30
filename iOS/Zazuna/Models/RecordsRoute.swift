//
//  RecordsRoute.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct RecordsRoute: Identifiable, Hashable, Sendable {
    var id: Self { self }
    
    let title: String
    let period: String
    let query: SearchQuery
}
