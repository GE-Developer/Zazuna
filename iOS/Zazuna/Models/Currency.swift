//
//  Currency.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct Currency: Identifiable, Hashable {
    let code: String
    let name: String
    let symbol: String
    
    let country: String?
    let flag: String?
    
    var id: String { code }
}
