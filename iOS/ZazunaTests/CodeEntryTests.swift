//
//  CodeEntryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct CodeEntryTests {
    @Test func onlyDigitsUpToTheLengthOfACodeAreKept() {
        let code = CodeEntry()
        
        code.text = "12 34-5"
        #expect(code.text == "12345")
        #expect(!code.isComplete)
        
        code.text = "1234567"
        #expect(code.text == "123456")
        #expect(code.isComplete)
    }
    
    @Test func aRejectedCodeIsClearedAndTypingRemovesTheError() {
        let code = CodeEntry()
        var edits = 0
        code.onEdit = { edits += 1 }
        code.text = "123456"
        #expect(edits == 1)
        
        code.reject("Неверный код")
        #expect(code.text.isEmpty)
        #expect(code.error == "Неверный код")
        #expect(edits == 1)
        
        code.text = "1"
        #expect(code.error == nil)
        #expect(edits == 2)
    }
    
    @Test func aNewCodeStartsTheWaitAndReplacesTheOldOne() {
        let code = CodeEntry()
        code.reject("Неверный код")
        code.text = "12"
        #expect(code.canResend)
        #expect(code.resendTitle == L10n("Auth.Verify.resend"))
        
        code.resent()
        #expect(!code.canResend)
        #expect(code.resendTitle != L10n("Auth.Verify.resend"))
        #expect(code.text.isEmpty)
        #expect(code.error == nil)
        #expect(code.hint == L10n("Auth.Code.resent"))
        #expect(code.sentCount == 1)
        
        code.hideHint()
        #expect(code.hint == nil)
    }
    
    @Test func openingTheScreenStartsTheWait() {
        let code = CodeEntry()
        
        code.start()
        
        #expect(!code.canResend)
        #expect(code.sentCount == 0)
    }
    
    @Test func aLimitOfTheServerStartsTheWaitWithoutANewCode() {
        let code = CodeEntry()
        code.text = "123456"
        
        code.waitAgain()
        
        #expect(!code.canResend)
        #expect(code.sentCount == 0)
        #expect(code.text == "123456")
    }
}
