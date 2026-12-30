//
//  AIContext.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct AIContext: Encodable, Sendable, Equatable {
    var name: String?
    var payments: [AIItemRef]?
    var plans: [AIItemRef]?
    var goals: [AIItemRef]?
    var debts: [AIItemRef]?
    var assets: [AIItemRef]?
    var files: [AIFileRef]?
    var statement: AIStatement?
    
    let language: String
    let today: String
    let categories: [AICategory]
    
    init(language: String, today: String, categories: [AICategory], files: [AIFileRef]? = nil) {
        self.language = language
        self.today = today
        self.categories = categories
        self.files = files
    }
}
