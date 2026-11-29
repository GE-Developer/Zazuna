//
//  PercentFormatter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PercentFormatter {
    let locale: Locale
    
    func string(for share: CostShare) -> String {
        switch share.percent {
        case 0 where share.fraction > 0: "<\(percent(0.01))"
        case 100 where share.fraction < 1: ">\(percent(0.99))"
        default: percent(Double(share.percent) / 100)
        }
    }
    
    func ratioString(_ value: Double) -> String {
        value
            .formatted(.percent.precision(.fractionLength(0...1)).locale(locale))
            .replacingOccurrences(of: "-", with: "\u{2212}")
    }
    
    func signedString(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(0)).sign(strategy: .always()).locale(locale))
    }
    
    func percent(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }
}
