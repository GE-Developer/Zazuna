//
//  Animation + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension Animation {
    static var feedback: Animation {
        .timingCurve(0.25, 0.1, 0.25, 1, duration: 0.2)
    }
    
    static var enter: Animation {
        .timingCurve(0.23, 1, 0.32, 1, duration: 0.2)
    }
    
    static var exit: Animation {
        .timingCurve(0.23, 1, 0.32, 1, duration: 0.15)
    }
    
    static var press: Animation {
        .timingCurve(0.23, 1, 0.32, 1, duration: 0.12)
    }
    
    static var release: Animation {
        .spring(duration: 0.25, bounce: 0)
    }
    
    static var cascade: Animation {
        .timingCurve(0.23, 1, 0.32, 1, duration: 0.3)
    }
    
    static var sweep: Animation {
        .easeInOut(duration: 1.6).delay(0.5)
    }
    
    static func zazuna(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .spring(duration: 0.3, bounce: 0)
    }
    
    static func root(reduceMotion: Bool) -> Animation {
        reduceMotion ? .feedback : .spring(duration: 0.4, bounce: 0)
    }
}

extension Spring {
    static var shake: Spring {
        Spring(duration: 0.3, bounce: 0.8)
    }
}
