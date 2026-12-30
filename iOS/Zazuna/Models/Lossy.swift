//
//  Lossy.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct Lossy<Value: Decodable>: Decodable {
    let value: Value?
    
    init(from decoder: any Decoder) throws {
        value = try? Value(from: decoder)
    }
}
