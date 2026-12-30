//
//  SearchResult.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SearchResult: Sendable, Equatable {
    let main: SearchPeriod
    let compare: SearchPeriod?
    let groups: [SearchGroup]
    let entries: [SearchEntry]
}
