//
//  ChangeNameViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class ChangeNameViewModel {
    var name: String {
        didSet {
            let clamped = AuthValidator.clampedName(name)
            if clamped != name {
                name = clamped
            }
        }
    }
    
    var canSubmit: Bool {
        AuthValidator.normalizedName(name) != (profile.name ?? "")
    }
    
    let title: String
    let nameTitle = L10n("Auth.name")
    let namePrompt = L10n("Auth.Name.prompt")
    let titles = CommonTitles()
    
    private let profile = ProfileManager.shared
    private let changes = ChangeRunner()
    
    init() {
        let currentName = ProfileManager.shared.name
        name = currentName ?? ""
        title = NameAction(name: currentName).title
    }
    
    func save() -> Bool {
        guard canSubmit else { return false }
        return changes.run(.success) { profile.rename(name) }
    }
}
