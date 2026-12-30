//
//  CatalogSection.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct CatalogSection: Identifiable, Hashable {
    var id: String { title }
    
    let title: String
    let services: [ServicePreset]
}
