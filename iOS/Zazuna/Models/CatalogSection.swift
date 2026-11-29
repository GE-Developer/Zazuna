//
//  CatalogSection.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct CatalogSection: Identifiable, Hashable {
    let title: String
    let services: [ServicePreset]
    
    var id: String { title }
}
