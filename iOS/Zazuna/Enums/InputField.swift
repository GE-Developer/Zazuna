//
//  InputField.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum InputField: Hashable {
    case name
    case amount
    case saved
    case split(UUID)
    case website
    case note
    
    var limit: Int? {
        self == .name ? Metrics.nameLimit : nil
    }
}
