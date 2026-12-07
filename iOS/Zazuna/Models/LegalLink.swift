//
//  LegalLink.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct LegalLink: Identifiable, Hashable {
    let title: String
    let url: URL
    
    var id: URL {
        url
    }
}
