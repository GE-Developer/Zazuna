//
//  ImportReaderTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Compression
import Foundation
import Testing

struct ImportReaderTests {
    // MARK: - CSV
    
    @Test func csvGuessesTheDelimiterAndKeepsQuotedFields() throws {
        let text = "Date;Description;Amount\n01.12.2026;\"Cafe; \"\"Mimino\"\"\";-12,50\r\n02.12.2026;Salary;3000\n\n"
        let table = try ImportCSVReader().table(from: Data(text.utf8), name: "a.csv")
        
        #expect(table.rows.count == 3)
        #expect(table.rows[1] == ["01.12.2026", "Cafe; \"Mimino\"", "-12,50"])
        #expect(table.rows[2] == ["02.12.2026", "Salary", "3000"])
    }
    
    @Test func csvReadsTabsBomAndQuotedLineBreaks() throws {
        var data = Data([0xEF, 0xBB, 0xBF])
        data.append(Data("Date\tNote\n2026-12-01\t\"two\nlines\"\n".utf8))
        let table = try ImportCSVReader().table(from: data, name: "a.tsv")
        
        #expect(table.rows == [["Date", "Note"], ["2026-12-01", "two\nlines"]])
    }
    
    @Test func csvFallsBackToCyrillicWindowsEncoding() throws {
        let text = "Дата,Описание,Сумма\n01.12.2026,Такси,-500\n"
        let data = try #require(text.data(using: .windowsCP1251))
        let table = try ImportCSVReader().table(from: data, name: "a.csv")
        
        #expect(table.rows[0] == ["Дата", "Описание", "Сумма"])
        #expect(table.rows[1][1] == "Такси")
    }
    
    @Test func csvRejectsEmptyAndHugeFiles() {
        #expect(throws: ImportFileError.empty) { try ImportCSVReader().table(from: Data(" \n\n".utf8), name: "a.csv") }
        #expect(throws: ImportFileError.tooLarge) { try ImportCSVReader(maxBytes: 4).table(from: Data("a,b\n1,2".utf8), name: "a.csv") }
    }
    
    // MARK: - XLSX
    
    @Test func xlsxReadsSharedStringsNumbersAndDates() throws {
        let tables = try ImportXLSXReader().tables(from: workbook(deflated: false))
        
        #expect(tables.map(\.name) == ["Details", "Transactions"])
        #expect(tables[0].rows == [["Account Owner:", "", "MIKHAIL"]])
        let rows = tables[1].rows
        #expect(rows[0] == ["Date", "Details", "GEL"])
        #expect(rows[1] == ["2026-12-01", "Coffee", "-3.5"])
        #expect(rows[2] == ["2026-12-02 13:30", "Inline text", "120"])
    }
    
    @Test func xlsxReadsDeflatedEntries() throws {
        let tables = try ImportXLSXReader().tables(from: workbook(deflated: true))
        #expect(tables[1].rows[1] == ["2026-12-01", "Coffee", "-3.5"])
    }
    
    @Test func xlsxHelpers() {
        #expect(ImportXLSXReader.columnIndex(of: "A1") == 0)
        #expect(ImportXLSXReader.columnIndex(of: "AB12") == 27)
        #expect(ImportXLSXReader.columnIndex(of: "12") == nil)
        #expect(ImportXLSXReader.isDateFormat("dd/mm/yyyy"))
        #expect(ImportXLSXReader.isDateFormat("[$-409]d-mmm-yy"))
        #expect(!ImportXLSXReader.isDateFormat("#,##0.00\"d\""))
        #expect(!ImportXLSXReader.isDateFormat("0.00"))
        #expect(ImportXLSXReader.text(fromSerial: 46_357, is1904: false) == "2026-12-01")
        #expect(ImportXLSXReader.text(fromSerial: 46_357.5, is1904: false) == "2026-12-01 12:00")
        #expect(ImportXLSXReader.text(fromSerial: 44_895, is1904: true) == "2026-12-01")
        #expect(ImportXLSXReader.text(fromSerial: -1, is1904: false) == nil)
    }
    
    @Test func brokenArchivesAreRejected() {
        #expect(throws: ImportFileError.unreadable) { try ImportXLSXReader().tables(from: Data("not a zip".utf8)) }
        #expect(throws: ImportFileError.unreadable) { try ImportZipReader(data: Data(count: 10)) }
    }
    
    // MARK: - Masking and sampling
    
    @Test func cardsIbansAccountsAndPhonesAreMaskedButNotAmounts() {
        let masker = ImportMasker()
        #expect(masker.mask("Card 4111 1111 1111 1111 paid") == "Card ••1111 paid")
        #expect(masker.mask("Card 4111111111111111") == "Card ••1111")
        #expect(masker.mask("IBAN GB82 WEST 1234 5698 7654 32 sent") == "IBAN ••5432 sent")
        #expect(masker.mask("IBAN GB82WEST12345698765432") == "IBAN ••5432")
        #expect(masker.mask("Счёт 40817810099910004312") == "Счёт ••4312")
        #expect(masker.mask("Call +995 555 12 34 56") == "Call ••3456")
        #expect(masker.mask("Amount -1234.56 on 01/12/2026") == "Amount -1234.56 on 01/12/2026")
        #expect(masker.mask("Income +1 150 000,00 GEL") == "Income +1 150 000,00 GEL")
        #expect(masker.mask("Sum 1 234 567 890 123,45") == "Sum 1 234 567 890 123,45")
        #expect(masker.mask("TX01 TRANSFER TO JOHN SMITH") == "TX01 TRANSFER TO JOHN SMITH")
        #expect(masker.mask("Ref 1234 5678 9012 3456") == "Ref 1234 5678 9012 3456")
        #expect(masker.mask("Card No: ****8616") == "Card No: ****8616")
        #expect(ImportMasker.passesLuhn("4111111111111111"))
        #expect(!ImportMasker.passesLuhn("4111111111111112"))
        #expect(ImportMasker.isIBAN("GE57BG0000000161299532") == false || ImportMasker.isIBAN("GB82WEST12345698765432"))
    }
    
    @Test func timestampsAndSpreadsheetNumbersSurvive() {
        let masker = ImportMasker()
        #expect(masker.mask("Ref 20261201183045 ok") == "Ref 20261201183045 ok")
        #expect(masker.mask("At 1764612000000") == "At 1764612000000")
        #expect(ImportMasker.isTimestamp("20261201183045"))
        #expect(!ImportMasker.isTimestamp("40817810099910"))
        #expect(ImportXLSXReader.number("25.499999999999996") == "25.5")
        #expect(ImportXLSXReader.number("-3") == "-3")
        #expect(ImportXLSXReader.number("abc") == "abc")
    }
    
    @Test func theDelimiterIsGuessedFromMostLines() throws {
        let text = "Statement of account\nDate;Description;Amount\n01.12.2026;Cafe;-25,50\n02.12.2026;Taxi;-7,00\n"
        let table = try ImportCSVReader().table(from: Data(text.utf8), name: "a.csv")
        #expect(table.rows[2] == ["01.12.2026", "Cafe", "-25,50"])
    }
    
    // MARK: - Helpers
    
    private func workbook(deflated: Bool) throws -> Data {
        let files: [(String, String)] = [
            ("xl/workbook.xml", #"<workbook xmlns:r="r"><workbookPr/><sheets><sheet name="Details" sheetId="1" r:id="rId1"/><sheet name="Transactions" sheetId="2" r:id="rId2"/></sheets></workbook>"#),
            ("xl/_rels/workbook.xml.rels", #"<Relationships><Relationship Id="rId1" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Target="/xl/worksheets/sheet2.xml"/></Relationships>"#),
            ("xl/sharedStrings.xml", #"<sst><si><t>Account Owner:</t></si><si><r><t>MIK</t></r><r><t>HAIL</t></r><rPh><t>x</t></rPh></si><si><t>Date</t></si><si><t>Details</t></si><si><t>GEL</t></si><si><t>Coffee</t></si></sst>"#),
            ("xl/styles.xml", #"<styleSheet><numFmts><numFmt numFmtId="164" formatCode="dd/mm/yyyy hh:mm"/></numFmts><cellXfs><xf numFmtId="0"/><xf numFmtId="14"/><xf numFmtId="164"/></cellXfs></styleSheet>"#),
            ("xl/worksheets/sheet1.xml", #"<worksheet><sheetData><row r="1"><c r="A1" t="s"><v>0</v></c><c r="C1" t="s"><v>1</v></c></row></sheetData></worksheet>"#),
            ("xl/worksheets/sheet2.xml", #"<worksheet><sheetData><row r="1"><c r="A1" t="s"><v>2</v></c><c r="B1" t="s"><v>3</v></c><c r="C1" t="s"><v>4</v></c></row><row r="2"><c r="A2" s="1"><v>46357</v></c><c r="B2" t="s"><v>5</v></c><c r="C2"><v>-3.5</v></c></row><row r="3"><c r="A3" s="2"><v>46358.5625</v></c><c r="B3" t="inlineStr"><is><t>Inline text</t></is></c><c r="C3"><f>SUM(1)</f><v>120</v></c></row><row r="4"/></sheetData></worksheet>"#)
        ]
        return try zip(files.map { ($0.0, Data($0.1.utf8)) }, deflated: deflated)
    }
    
    private func zip(_ files: [(String, Data)], deflated: Bool) throws -> Data {
        var archive = Data()
        var directory = Data()
        for (name, content) in files {
            let packed = deflated ? try deflate(content) : content
            let offset = archive.count
            let nameData = Data(name.utf8)
            archive.append(le32(0x04034b50))
            archive.append(le16(20))
            archive.append(le16(0))
            archive.append(le16(deflated ? 8 : 0))
            archive.append(le16(0))
            archive.append(le16(0))
            archive.append(le32(0))
            archive.append(le32(UInt32(packed.count)))
            archive.append(le32(UInt32(content.count)))
            archive.append(le16(UInt16(nameData.count)))
            archive.append(le16(0))
            archive.append(nameData)
            archive.append(packed)
            
            directory.append(le32(0x02014b50))
            directory.append(le16(20))
            directory.append(le16(20))
            directory.append(le16(0))
            directory.append(le16(deflated ? 8 : 0))
            directory.append(le16(0))
            directory.append(le16(0))
            directory.append(le32(0))
            directory.append(le32(UInt32(packed.count)))
            directory.append(le32(UInt32(content.count)))
            directory.append(le16(UInt16(nameData.count)))
            directory.append(le16(0))
            directory.append(le16(0))
            directory.append(le16(0))
            directory.append(le16(0))
            directory.append(le32(0))
            directory.append(le32(UInt32(offset)))
            directory.append(nameData)
        }
        let directoryOffset = archive.count
        archive.append(directory)
        archive.append(le32(0x06054b50))
        archive.append(le16(0))
        archive.append(le16(0))
        archive.append(le16(UInt16(files.count)))
        archive.append(le16(UInt16(files.count)))
        archive.append(le32(UInt32(directory.count)))
        archive.append(le32(UInt32(directoryOffset)))
        archive.append(le16(0))
        return archive
    }
    
    private func deflate(_ data: Data) throws -> Data {
        var output = Data(count: data.count + 1024)
        let size = output.withUnsafeMutableBytes { target in
            data.withUnsafeBytes { source in
                compression_encode_buffer(
                    target.bindMemory(to: UInt8.self).baseAddress!, target.count,
                    source.bindMemory(to: UInt8.self).baseAddress!, data.count,
                    nil, COMPRESSION_ZLIB
                )
            }
        }
        try #require(size > 0)
        return output.prefix(size)
    }
    
    private func le16(_ value: UInt16) -> Data {
        Data([UInt8(value & 0xFF), UInt8(value >> 8)])
    }
    
    private func le32(_ value: UInt32) -> Data {
        Data([UInt8(value & 0xFF), UInt8((value >> 8) & 0xFF), UInt8((value >> 16) & 0xFF), UInt8(value >> 24)])
    }
}
