//
//  String + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension String {
    func capitalizedFirst(with locale: Locale) -> String {
        prefix(1).capitalized(with: locale) + dropFirst()
    }
}
