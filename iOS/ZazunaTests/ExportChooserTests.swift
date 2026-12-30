//
//  ExportChooserTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct ExportChooserTests {
    @Test func emptySectionsAreNeverChosen() {
        let chooser = ExportChooser(counts: [.payments: 3, .spends: 0, .income: 12], excluded: [])
        
        #expect(chooser.chosen == [.payments, .income])
        #expect(!chooser.isAvailable(.spends))
        #expect(!chooser.isOn(.spends))
    }
    
    @Test func switchedOffSectionsStayOutAndOrderIsFixed() {
        let chooser = ExportChooser(counts: [.payments: 3, .spends: 7, .income: 12], excluded: [.payments])
        
        #expect(chooser.chosen == [.spends, .income])
        #expect(chooser.isAvailable(.payments))
        #expect(!chooser.isOn(.payments))
        #expect(ExportChooser(counts: [:], excluded: []).chosen.isEmpty)
    }
}
