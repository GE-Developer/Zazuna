//
//  ZazunaApp.swift
//  Zazuna
//
//  Created by Mikhail Bukhrashvili on 24.11.26.
//

import SwiftUI

@main
struct ZazunaApp: App {
    init() {
        ReminderManager.shared.configure()
        SampleData.fillIfEmpty()
    }
    
    var body: some Scene {
        WindowGroup {
            LaunchView()
        }
        .commands { AppCommands() }
    }
}
