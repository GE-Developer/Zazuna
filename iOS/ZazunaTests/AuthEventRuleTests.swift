//
//  AuthEventRuleTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AuthEventRuleTests {
    private let anna = UUID()
    private let boris = UUID()
    private let states: [AuthState] = [.checking, .signedOut, .signedIn]
    
    // MARK: - Events
    
    @Test func theLaunchOpensTheSavedSessionOrSignsOutKeepingTheData() {
        for state in states {
            #expect(step(.initialSession, session: anna, state: state) == .resume)
            #expect(step(.initialSession, session: nil, state: state) == .signOutKeepingData)
        }
    }
    
    @Test func signingInNeedsASession() {
        for state in states {
            #expect(step(.signedIn, session: anna, state: state) == .activate)
            #expect(step(.signedIn, session: nil, state: state) == .ignore)
        }
        #expect(step(.signedIn, session: boris, current: anna, state: .signedIn) == .activate)
    }
    
    @Test func aRefreshBeforeTheLaunchEventSignsIn() {
        #expect(step(.refreshed, session: anna, state: .checking) == .activate)
        #expect(step(.refreshed, session: anna, current: anna, state: .checking) == .activate)
    }
    
    @Test func aRefreshOfTheSameUserOnlyUpdatesTheDetails() {
        #expect(step(.refreshed, session: anna, current: anna, state: .signedIn) == .updateDetails)
    }
    
    @Test func aRefreshOfAStrangerEndsTheSession() {
        #expect(step(.refreshed, session: boris, current: anna, state: .signedIn) == .endStraySession)
        #expect(step(.refreshed, session: boris, state: .signedOut) == .endStraySession)
    }
    
    @Test func aRefreshWithoutASessionIsIgnored() {
        for state in states {
            #expect(step(.refreshed, session: nil, state: state) == .ignore)
            #expect(step(.refreshed, session: nil, current: anna, state: state) == .ignore)
        }
    }
    
    @Test func signingOutAlwaysEndsTheSession() {
        for state in states {
            #expect(step(.signedOut, session: nil, current: anna, state: state) == .endSession)
            #expect(step(.signedOut, session: anna, current: anna, state: state) == .endSession)
        }
    }
    
    @Test func otherEventsAreIgnored() {
        for state in states {
            #expect(step(.ignored, session: anna, state: state) == .ignore)
            #expect(step(.ignored, session: nil, current: anna, state: state) == .ignore)
        }
    }
    
    // MARK: - Gate
    
    @Test func theGateFollowsTheState() {
        #expect(AuthGate(state: .checking, isFinishingSignUp: true, needsPassword: true) == .checking)
        #expect(AuthGate(state: .signedOut, isFinishingSignUp: false, needsPassword: true) == .signingIn)
        #expect(AuthGate(state: .signedIn, isFinishingSignUp: false, needsPassword: false) == .signedIn)
    }
    
    @Test func anUnfinishedSignUpKeepsTheSignInScreens() {
        #expect(AuthGate(state: .signedIn, isFinishingSignUp: true, needsPassword: false) == .signingIn)
        #expect(AuthGate(state: .signedIn, isFinishingSignUp: true, needsPassword: true) == .signingIn)
        #expect(AuthGate(state: .signedIn, isFinishingSignUp: false, needsPassword: true) == .needsPassword)
    }
    
    // MARK: - Root screen
    
    @Test func theRootScreenFollowsTheGateBeforeTheData() {
        #expect(RootPhase(gate: .checking, isRestoring: true, isAsking: true) == .loading)
        #expect(RootPhase(gate: .signingIn, isRestoring: true, isAsking: true) == .auth)
        #expect(RootPhase(gate: .needsPassword, isRestoring: true, isAsking: true) == .setPassword)
    }
    
    @Test func theRestoreComesBeforeTheBalanceQuestion() {
        #expect(RootPhase(gate: .signedIn, isRestoring: true, isAsking: true) == .restoring)
        #expect(RootPhase(gate: .signedIn, isRestoring: true, isAsking: false) == .restoring)
        #expect(RootPhase(gate: .signedIn, isRestoring: false, isAsking: true) == .balanceStart)
        #expect(RootPhase(gate: .signedIn, isRestoring: false, isAsking: false) == .session)
    }
    
    private func step(_ event: AuthEventKind, session: UUID?, current: UUID? = nil, state: AuthState) -> AuthStep {
        AuthEventRule.step(for: event, sessionUserID: session, currentUserID: current, state: state)
    }
}
