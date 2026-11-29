//
//  Animation + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension Animation {
    static func zazuna(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .snappy(duration: 0.3)
    }
}
