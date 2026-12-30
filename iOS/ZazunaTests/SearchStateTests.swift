//
//  SearchStateTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Testing

@MainActor
struct SearchStateTests {
    @Test func queryIsTheTextWithoutOuterSpaces() {
        let search = SearchState()
        search.text = "  кофе  "
        
        #expect(search.query == "кофе")
        #expect(search.hasQuery)
        
        search.text = "   "
        
        #expect(search.query.isEmpty)
        #expect(!search.hasQuery)
    }
    
    @Test func searchIsActiveWhileShownPresentedOrQueried() {
        let shown = SearchState()
        let presented = SearchState()
        let queried = SearchState()
        let blank = SearchState()
        shown.show()
        presented.isPresented = true
        queried.text = "кофе"
        blank.text = "  "
        
        #expect(!SearchState().isActive)
        #expect(shown.isActive)
        #expect(presented.isActive)
        #expect(queried.isActive)
        #expect(!blank.isActive)
    }
    
    @Test func emptyQueryMatchesEverythingAndAQueryIgnoresCaseAndAccents() {
        let search = SearchState()
        
        #expect(search.matches("Netflix"))
        
        search.text = "CAFE"
        
        #expect(search.matches("Netflix", "Café Pushkin"))
        #expect(!search.matches("Netflix", "Кино"))
    }
    
    @Test func resetClearsTheTextAndBothFlags() {
        let search = SearchState()
        search.text = "кофе"
        search.isPresented = true
        search.show()
        
        search.reset()
        
        #expect(search.text.isEmpty)
        #expect(!search.isPresented)
        #expect(!search.isShown)
    }
    
    @Test func endRunsTheActionAtOnceWhenTheFieldIsNotPresented() {
        let search = SearchState()
        
        search.end { search.show() }
        
        #expect(search.isShown)
    }
}
