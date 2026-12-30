//
//  LegalLink.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct LegalLink: Identifiable, Hashable {
    var id: URL {
        url
    }
    
    let title: String
    let url: URL
}
