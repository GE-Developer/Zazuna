//
//  WelcomeView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import AuthenticationServices
import SwiftUI

struct WelcomeView: View {
    @Environment(\.openURL) private var openURL
    @State private var vm: WelcomeViewModel
    
    init(router: AuthRouter) {
        _vm = State(initialValue: WelcomeViewModel(router: router))
    }
    
    var body: some View {
        content
            .toolbar(.hidden, for: .navigationBar)
            .task { await vm.loadLegalLinks() }
            .alert(vm.noticeTitle, isPresented: $vm.isShowingNotice) {
                Button(vm.titles.ok) {}
            } message: {
                Text(vm.noticeMessage)
            }
    }
}

// MARK: - Builder
extension WelcomeView {
    private var content: some View {
        AuthScreen(isLoading: vm.isLoading) {
            header
        } content: {
            EmptyView()
        } footer: {
            actions
        }
    }
    
    private var header: some View {
        VStack(spacing: Metrics.spaceXL) {
            languageMenu
                .frame(maxWidth: .infinity, alignment: .trailing)
            
            VStack(spacing: Metrics.spaceL) {
                BrandLogo(size: Metrics.welcomeLogo, isHero: true)
                    .padding(.vertical, Metrics.spaceL)
                
                Text(vm.title)
                    .font(.largeTitle.weight(.semibold))
                    .foregroundStyle(Color.zazuna.mainText)
                    .accessibilityAddTraits(.isHeader)
                
                Text(vm.message)
                    .font(.subheadline)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
    
    private var languageMenu: some View {
        Menu {
            Picker(vm.languageTitle, selection: $vm.languageID) {
                ForEach(vm.languages) { language in
                    Text(language.name)
                        .tag(language.id)
                }
            }
        } label: {
            IconLabel(title: vm.languageName, image: Image.system.language)
                .labelStyle(.titleAndIcon)
                .font(.footnote.weight(.medium))
                .foregroundStyle(Color.zazuna.mainText)
                .padding(.horizontal, Metrics.spaceM)
                .frame(minHeight: Metrics.pillHeight)
                .background(Color.zazuna.groupBackground, in: .capsule)
                .frame(minHeight: Metrics.hitTarget)
                .contentShape(.rect)
        }
        .pointerHighlight(.capsule)
        .disabled(vm.isLoading)
        .accessibilityLabel(vm.languageTitle)
        .accessibilityValue(vm.languageName)
    }
    
    private var actions: some View {
        VStack(spacing: Metrics.spaceS) {
            AuthButton(title: vm.signInTitle) {
                vm.showSignIn()
            }
            .disabled(vm.isLoading)
            
            orDivider
            appleButton
            
            if let formError = vm.formError {
                FieldMessage(text: formError, isError: true, alignment: .center)
            }
            
            signUpButton
            termsToggle
        }
    }
    
    private var orDivider: some View {
        HStack(spacing: Metrics.spaceM) {
            dividerLine
            Text(vm.orTitle)
                .font(.footnote)
                .foregroundStyle(Color.zazuna.secondaryText)
            dividerLine
        }
        .accessibilityHidden(true)
    }
    
    private var dividerLine: some View {
        Rectangle()
            .fill(Color.zazuna.hairline)
            .frame(height: Metrics.slotLine)
    }
    
    private var appleButton: some View {
        AppleSignInButton(title: vm.appleTitle, isLoading: vm.isLoading) { request in
            vm.prepareApple(request)
        } onCompletion: { result in
            completeApple(result)
        }
        .disabled(!vm.isTermsAccepted)
        .accessibilityHint(vm.termsHint)
    }
    
    private var signUpButton: some View {
        Button {
            vm.showSignUp()
        } label: {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Metrics.spaceXS) {
                    signUpText
                }
                VStack(spacing: Metrics.spaceXXS) {
                    signUpText
                }
            }
            .font(.footnote)
            .frame(maxWidth: .infinity, minHeight: Metrics.hitTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.pressableText)
        .disabled(!vm.canSignUp)
        .opacity(vm.isTermsAccepted ? 1 : Metrics.disabledOpacity)
        .accessibilityLabel(vm.signUpTitle)
        .accessibilityHint(vm.termsHint)
    }
    
    @ViewBuilder
    private var signUpText: some View {
        Text(vm.noAccountTitle)
            .foregroundStyle(Color.zazuna.secondaryText)
        Text(vm.signUpTitle)
            .fontWeight(.semibold)
            .foregroundStyle(Color.zazuna.accent)
    }
    
    private var termsToggle: some View {
        Toggle(isOn: $vm.isTermsAccepted.animation(.feedback)) {
            Text(vm.termsText)
        }
        .toggleStyle(.checkCircle)
        .accessibilityActions {
            ForEach(vm.legalLinks) { link in
                Button(link.title) {
                    openURL(link.url)
                }
            }
        }
    }
}

// MARK: - Logic
extension WelcomeView {
    private func completeApple(_ result: Result<ASAuthorizationAppleIDCredential, any Error>) {
        Task {
            await vm.completeApple(result)
        }
    }
}
