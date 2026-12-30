//
//  Currency.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct Currency: Identifiable, Hashable {
    var id: String { code }
    
    let code: String
    let name: String
    let symbol: String
    
    let country: String?
    let flag: String?
}
