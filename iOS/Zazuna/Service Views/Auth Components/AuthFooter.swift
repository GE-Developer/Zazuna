//
//  AuthFooter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AuthFooter<Action: View>: View {
    let error: String?
    
    @ViewBuilder let action: Action
    
    var body: some View {
        VStack(spacing: Metrics.spaceM) {
            if let error {
                FieldMessage(text: error, isError: true, alignment: .center)
            }
            
            action
        }
    }
}
