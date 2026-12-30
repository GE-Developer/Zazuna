//
//  ReceiptScanTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

struct ReceiptScanTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tbilisi")!
        return calendar
    }()
    private let food = UUID()
    private let cafe = UUID()
    
    private var today: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 15))!
    }
    
    private var filler: ReceiptFiller {
        ReceiptFiller(knownCodes: ["RUB", "GEL", "USD", "EUR"], calendar: calendar)
    }
    
    @Test func aCleanReceiptFillsEveryUntouchedField() {
        let scan = ReceiptScan(merchant: " Fix Price ", total: "970.00", currency: "rub", date: "2026-12-06", category: 0)
        let fill = filler.fill(scan, state: ReceiptFormState(), categories: [0: food, 1: cafe], today: today)
        
        #expect(fill.amount == Decimal(string: "970"))
        #expect(fill.currencyCode == "RUB")
        #expect(fill.day == day(2026, 12, 6))
        #expect(fill.categoryID == food)
        #expect(fill.note == "Fix Price")
        #expect(fill.marks.isEmpty)
    }
    
    @Test func fieldsTheUserTouchedStayTheirs() {
        let scan = ReceiptScan(merchant: "Wolt", total: "12.50", currency: "GEL", date: "2026-12-08", category: 1)
        let state = ReceiptFormState(isAmountTouched: true, isCurrencyTouched: true, isDayTouched: true, isCategoryTouched: true, isNoteTouched: true)
        let fill = filler.fill(scan, state: state, categories: [1: cafe], today: today)
        
        #expect(fill == ReceiptFill())
    }
    
    @Test func missingOrUnknownValuesAreMarkedNotGuessed() {
        let scan = ReceiptScan(total: "1 250,50", currency: "XYZ", date: "2026-12-31", category: 7, unsure: [.category])
        let fill = filler.fill(scan, state: ReceiptFormState(), categories: [0: food], today: today)
        
        #expect(fill.amount == nil)
        #expect(fill.currencyCode == nil)
        #expect(fill.day == nil)
        #expect(fill.categoryID == nil)
        #expect(fill.marks == [.amount, .currency, .date])
    }
    
    @Test func unsureAndOldDatesAreMarked() {
        let scan = ReceiptScan(total: "5", currency: "USD", date: "2026-08-01", category: 0, unsure: [.amount, .category])
        let fill = filler.fill(scan, state: ReceiptFormState(), categories: [0: food], today: today)
        
        #expect(fill.day == day(2026, 8, 1))
        #expect(fill.marks == [.amount, .date, .category])
    }
    
    @Test func choicesKeepOnlyUsableOptions() {
        let scan = ReceiptScan(
            total: "10",
            currency: "GEL",
            date: "2026-12-03",
            choices: [
                ReceiptChoice(field: "currency", options: ["gel", "USD", "XYZ", "GEL"]),
                ReceiptChoice(field: "date", options: ["2026-12-03", "2026-03-12", "2027-01-01"])
            ]
        )
        let fill = filler.fill(scan, state: ReceiptFormState(), categories: [:], today: today)
        
        #expect(fill.currencyOptions == ["GEL", "USD"])
        #expect(fill.dateOptions == [day(2026, 12, 3), day(2026, 3, 12)])
        #expect(fill.marks == [.currency, .date])
    }
    
    @Test func amountsAndDaysParseStrictly() {
        let parser = AIValueParser(calendar: calendar)
        
        #expect(parser.amount(from: "1250.5") == Decimal(string: "1250.5"))
        #expect(parser.amount(from: "0") == nil)
        #expect(parser.amount(from: "-3") == nil)
        #expect(parser.amount(from: "1e3") == nil)
        #expect(parser.day(from: "2024-02-29") == day(2024, 2, 29))
        #expect(parser.day(from: "2025-02-29") == nil)
        #expect(parser.day(from: "2026-1-5") == nil)
    }
    
    @Test func noneAnswersDecodeWithDefaults() throws {
        let scan = try AIClient.makeDecoder().decode(ReceiptScan.self, from: Data(#"{"kind":"none","reason":"Это меню."}"#.utf8))
        
        #expect(!scan.isReceipt)
        #expect(scan.reason == "Это меню.")
        #expect(scan.category == -1)
        #expect(scan.unsure.isEmpty)
    }
    
    @Test func requestsUseTheWireNames() throws {
        let request = AIRequest(
            v: 1,
            task: "receipt",
            callID: "id",
            context: AIContext(language: "ru", today: "2026-12-09", categories: [AICategory(i: 0, name: "Еда")]),
            input: AIInput(images: [AIImage(mime: "image/jpeg", data: "/9j/")])
        )
        let object = try JSONSerialization.jsonObject(with: AIClient.encode(request)) as? [String: Any]
        
        #expect(object?["call_id"] as? String == "id")
        #expect(object?["v"] as? Int == 1)
        #expect((object?["context"] as? [String: Any])?["today"] as? String == "2026-12-09")
    }
    
    @Test func imagesShrinkRotateAndLoseLocation() throws {
        let source = try jpeg(width: 4000, height: 3000, orientation: 6)
        let prepared = try ReceiptImagePreparer.receipt.prepare(source)
        let image = try #require(CGImageSourceCreateWithData(prepared as CFData, nil))
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(image, 0, nil) as? [CFString: Any])
        let width = try #require(properties[kCGImagePropertyPixelWidth] as? Int)
        let height = try #require(properties[kCGImagePropertyPixelHeight] as? Int)
        
        #expect(CGImageSourceGetType(image) as String? == UTType.jpeg.identifier)
        #expect(prepared.count <= ReceiptImagePreparer.receipt.maxBytes)
        #expect(width < height)
        #expect(Double(width * height) <= ReceiptImagePreparer.receipt.maxPixels * 1.01)
        #expect(properties[kCGImagePropertyGPSDictionary] == nil)
        #expect((properties[kCGImagePropertyOrientation] as? Int ?? 1) == 1)
    }
    
    @Test func smallImagesKeepTheirSizeAndGarbageIsRejected() throws {
        let prepared = try ReceiptImagePreparer.receipt.prepare(try jpeg(width: 800, height: 1200, orientation: 1))
        let image = try #require(CGImageSourceCreateWithData(prepared as CFData, nil))
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(image, 0, nil) as? [CFString: Any])
        
        #expect(properties[kCGImagePropertyPixelHeight] as? Int == 1200)
        #expect(throws: ReceiptImageError.self) { try ReceiptImagePreparer.receipt.prepare(Data("not an image".utf8)) }
        #expect(ReceiptImagePreparer.receipt.targetSide(width: 1000, height: 8000) == 4000)
        #expect(ReceiptImagePreparer.receipt.targetSide(width: 4000, height: 3000) == 1632)
    }
    
    @Test func retryPolicyDecisions() {
        let policy = AIRetryPolicy.task
        
        #expect(policy.next(after: AIFailure(.unauthorized), resends: 0, polls: 0, refreshed: false, elapsed: .zero) == .retry(after: .zero, refresh: true))
        #expect(policy.next(after: AIFailure(.unauthorized), resends: 0, polls: 0, refreshed: true, elapsed: .zero) == .stop)
        #expect(policy.next(after: AIFailure(.inProgress, retryAfter: 140), resends: 0, polls: 0, refreshed: false, elapsed: .zero) == .retry(after: .seconds(3), refresh: false))
        #expect(policy.next(after: AIFailure(.inProgress), resends: 0, polls: 6, refreshed: false, elapsed: .seconds(20)) == .retry(after: .seconds(3), refresh: false))
        #expect(policy.next(after: AIFailure(.inProgress), resends: 0, polls: 20, refreshed: false, elapsed: .zero) == .stop)
        #expect(policy.next(after: AIFailure(.inProgress), resends: 0, polls: 0, refreshed: false, elapsed: .seconds(58)) == .stop)
        #expect(policy.next(after: AIFailure(.aiTimeout), resends: 0, polls: 0, refreshed: false, elapsed: .seconds(30)) == .stop)
        #expect(policy.next(after: AIFailure(.aiBusy), resends: 0, polls: 0, refreshed: false, elapsed: .seconds(5)) == .retry(after: .seconds(1), refresh: false))
        #expect(policy.next(after: AIFailure(.aiBusy), resends: 1, polls: 0, refreshed: false, elapsed: .seconds(5)) == .stop)
        #expect(policy.next(after: AIFailure(.aiBusy), resends: 0, polls: 0, refreshed: false, elapsed: .seconds(25)) == .stop)
        #expect(policy.next(after: AIFailure(.limit), resends: 0, polls: 0, refreshed: false, elapsed: .zero) == .stop)
        #expect(policy.next(after: AIFailure(.rate, retryAfter: 60), resends: 0, polls: 0, refreshed: false, elapsed: .zero) == .stop)
        #expect(policy.next(after: AIFailure(.unreadable), resends: 0, polls: 0, refreshed: false, elapsed: .zero) == .stop)
    }
    
    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }
    
    private func jpeg(width: Int, height: Int, orientation: Int) throws -> Data {
        let space = CGColorSpaceCreateDeviceRGB()
        let context = try #require(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        for index in 0..<40 {
            context.setFillColor(CGColor(red: Double(index % 7) / 7, green: Double(index % 5) / 5, blue: Double(index % 3) / 3, alpha: 1))
            context.fill(CGRect(x: index * width / 40, y: 0, width: width / 40, height: height))
        }
        let image = try #require(context.makeImage())
        let output = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil))
        let properties: [CFString: Any] = [
            kCGImagePropertyOrientation: orientation,
            kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 41.7, kCGImagePropertyGPSLongitude: 44.8],
            kCGImageDestinationLossyCompressionQuality: 0.95
        ]
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        #expect(CGImageDestinationFinalize(destination))
        return output as Data
    }
}
