//
//  ExportFormulaTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct ExportFormulaTests {
    private let builder = CSVBuilder(locale: Locale(identifier: "en_US"))
    
    private func cells(_ values: [String]) -> String {
        String(builder.text(header: [], rows: [values]).dropFirst().split(separator: "\r\n").last ?? "")
    }
    
    @Test func formulaLikeTextIsNeutralized() {
        #expect(cells(["=SUM(A1)"]) == "'=SUM(A1)")
        #expect(cells(["+7 Телеком"]) == "'+7 Телеком")
        #expect(cells(["-x"]) == "'-x")
        #expect(cells(["@cmd"]) == "'@cmd")
    }
    
    @Test func numbersAndPlainTextStayAsTheyAre() {
        #expect(cells(["-12.5", "+7", "Netflix", "100"]) == "-12.5,+7,Netflix,100")
    }
    
    @Test func neutralizedValueIsStillQuotedWhenNeeded() {
        #expect(cells(["=A1,B1"]) == "\"'=A1,B1\"")
    }
    
    @MainActor
    @Test func everyExporterGoesThroughTheProtection() async throws {
        let payment = Fixture.payment(name: "=HYPERLINK(1)")
        let rows = [Fixture.record(.spending, 10, on: "2026-03-01", note: "@note")]
        let payments = try await PaymentExporter().file(for: [payment], today: Fixture.day("2026-03-10")) { _ in nil }.text()
        let spends = try await SpendExporter().file(kind: .spending, today: Fixture.day("2026-03-10"), baseCode: "RUB", baseAmount: { $0.amount }, category: { _ in nil }, load: { rows }).text()
        
        #expect(payments.contains("'=HYPERLINK(1)"))
        #expect(spends.contains("'@note"))
    }
}
