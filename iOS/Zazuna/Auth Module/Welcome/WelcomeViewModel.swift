//
//  WelcomeViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import AuthenticationServices
import Foundation

@MainActor
@Observable
final class WelcomeViewModel {
    var isTermsAccepted = false {
        didSet { formError = nil }
    }
    
    var isShowingNotice: Bool {
        get { auth.notice != nil && !appRouter.isAssistantOnScreen }
        set { if !newValue { auth.notice = nil } }
    }
    
    var noticeTitle: String {
        auth.notice?.title ?? ""
    }
    
    var noticeMessage: String {
        auth.notice?.message ?? ""
    }
    
    var languageID: String {
        get { language.currentLanguageID }
        set {
            guard newValue != language.currentLanguageID else { return }
            haptics.play(.selection)
            language.currentLanguageID = newValue
        }
    }
    
    var languageName: String {
        Language.nativeName(of: language.currentLanguageID)
    }
    
    var termsHint: String {
        isTermsAccepted ? "" : L10n("Auth.termsHint")
    }
    
    var termsText: AttributedString {
        var text = AttributedString(L10n("Auth.Terms.accept \(termsTitle) \(privacyTitle)"))
        for link in legalLinks {
            guard let range = text.range(of: link.title) else { continue }
            text[range].link = link.url
        }
        return text
    }
    
    var canSignUp: Bool {
        isTermsAccepted && !isLoading
    }
    
    private(set) var isLoading = false
    private(set) var formError: String?
    private(set) var legalLinks: [LegalLink] = []
    
    let title = L10n("Auth.Welcome.title")
    let message = L10n("Auth.Welcome.message")
    let appleTitle = L10n("Auth.Apple.continue")
    let signInTitle = L10n("Auth.signIn")
    let orTitle = L10n("Auth.or")
    let noAccountTitle = L10n("Auth.Welcome.noAccount")
    let signUpTitle = L10n("Auth.Welcome.signUp")
    let languageTitle = L10n("Language.title")
    let titles = CommonTitles()
    let languages: [Language]
    
    private let auth = AuthManager.shared
    private let links = LinkStore.shared
    private let language = LanguageManager.shared
    private let haptics = HapticsManager.shared
    private let apple = AppleAuthorization()
    private let router: AuthRouter
    private let appRouter = AppRouter.shared
    private let termsTitle = L10n("Auth.Terms.terms")
    private let privacyTitle = L10n("Auth.Terms.privacy")
    
    init(router: AuthRouter) {
        self.router = router
        languages = Language.available(in: .main, current: LanguageManager.shared.currentLanguageID)
        legalLinks = currentLegalLinks()
    }
    
    func loadLegalLinks() async {
        await links.refresh()
        legalLinks = currentLegalLinks()
    }
    
    func showSignIn() {
        router.push(.signIn())
    }
    
    func showSignUp() {
        guard isTermsAccepted else { return }
        router.push(.signUp)
    }
    
    func prepareApple(_ request: ASAuthorizationAppleIDRequest) {
        apple.prepare(request)
    }
    
    func completeApple(_ result: Result<ASAuthorizationAppleIDCredential, any Error>) async {
        guard !isLoading, isTermsAccepted else { return }
        isLoading = true
        formError = nil
        defer { isLoading = false }
        do {
            let credential = try apple.credential(from: result)
            try await auth.signInWithApple(credential, acceptsTerms: true)
        } catch {
            guard error != .cancelled else { return }
            formError = error.message
        }
    }
    
    private func currentLegalLinks() -> [LegalLink] {
        [(termsTitle, AppLink.terms.url), (privacyTitle, AppLink.privacy.url)].compactMap { title, url in
            url.map { LegalLink(title: title, url: $0) }
        }
    }
}
