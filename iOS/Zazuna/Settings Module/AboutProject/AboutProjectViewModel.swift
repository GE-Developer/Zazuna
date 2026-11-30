//
//  AboutProjectViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AboutProjectViewModel {
    var title: String {
        L10n("Project.title")
    }
    
    var aboutTitle: String {
        L10n("Project.about")
    }
    
    var description: AttributedString {
        let text = L10n("Project.description")
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }
    
    var developersTitle: String {
        L10n("Project.developers")
    }
    
    var developerTitle: String {
        L10n("Project.developer")
    }
    
    var message: String {
        L10n("Project.message")
    }
    
    let developerName = "MICHAEL"
    let developerURL = AppLink.developer.url
}
