//
//  Image + Balance.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension SystemImage {
    var balance: Image {
        Image(systemName: "wallet.bifold")
    }
    
    var sign: Image {
        Image(systemName: "plusminus")
    }
    
    var balanceStart: Image {
        flag
    }
    
    var balanceAdjustment: Image {
        Image(systemName: "equal.circle")
    }
}
