//
//  AuthValidatorTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AuthValidatorTests {
    @Test func emailIsTrimmedAndLowercased() {
        #expect(AuthValidator.normalizedEmail("  Anna@Example.COM \n") == "anna@example.com")
    }
    
    @Test func emailNeedsNameDomainAndZone() {
        #expect(AuthValidator.isValidEmail("anna@example.com"))
        #expect(AuthValidator.isValidEmail("a.b+c@mail.example.org"))
        #expect(!AuthValidator.isValidEmail("anna@example"))
        #expect(!AuthValidator.isValidEmail("@example.com"))
        #expect(!AuthValidator.isValidEmail("anna@@example.com"))
        #expect(!AuthValidator.isValidEmail("an na@example.com"))
        #expect(!AuthValidator.isValidEmail("anna@example.c"))
        #expect(!AuthValidator.isValidEmail("anna@.com"))
    }
    
    @Test func passwordNeedsEightCharacters() {
        #expect(!AuthValidator.isValidPassword("1234567"))
        #expect(AuthValidator.isValidPassword("12345678"))
    }
    
    @Test func codeKeepsSixLatinDigits() {
        #expect(AuthValidator.normalizedCode("12 34-56 78") == "123456")
        #expect(AuthValidator.normalizedCode("١٢٣٤٥٦") == "")
        #expect(AuthValidator.isValidCode(" 123456 "))
        #expect(!AuthValidator.isValidCode("12345"))
    }
}
