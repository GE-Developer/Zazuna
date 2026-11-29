//
//  NewSpendIntent + App.swift
//  Zazuna
//
//  Created by GE-Developer
//

extension NewSpendIntent {
    @MainActor
    func open() {
        AppRouter.shared.open(.spend)
    }
}
