//
//  ExportFileItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ExportFileItem: Identifiable, Hashable {
    var id: String { name }
    
    let name: String
    let count: Int
}
