//
//  AppCommands.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AppCommands: Commands {
    @State private var vm = HomeViewModel()
    
    private let router = AppRouter.shared
    
    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button(vm.addTitle) { router.addItem() }
                .keyboardShortcut("n")
            if vm.hasSecondCommand {
                Button(vm.secondTitle) { router.addSecondItem() }
                    .keyboardShortcut("n", modifiers: [.command, .shift])
            }
        }
        
        CommandGroup(after: .sidebar) {
            ForEach(RootTab.allCases, id: \.self) { tab in
                Button(tab.title) { router.selectedTab = tab }
                    .keyboardShortcut(KeyEquivalent(tab.shortcut))
                    .disabled(router.isShowingAssistant)
            }
        }
    }
}
