//
//  IconLabel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct IconLabel: View {
    let title: String
    let image: Image
    
    var body: some View {
        Label {
            Text(title)
        } icon: {
            image
        }
    }
}
