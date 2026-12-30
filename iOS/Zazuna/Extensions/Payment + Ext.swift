//
//  Payment + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension Payment {
    mutating func apply(_ service: ServicePreset) {
        name = service.name
        website = service.website
        icon = service.icon
        colorHex = service.colorHex
    }
}
