//
//  ScreenshotTests.swift
//  ZazunaUITests
//
//  Created by GE-Developer
//

import XCTest

final class ScreenshotTests: XCTestCase {
    private enum Tab {
        case trends
        case expenses
        case income
        case assets
        
        var title: String {
            switch self {
            case .trends: "Trends"
            case .expenses: "Expenses"
            case .income: "Income"
            case .assets: "Assets"
            }
        }
        
        var symbol: String {
            switch self {
            case .trends: "chart.bar.xaxis"
            case .expenses: "cart"
            case .income: "banknote"
            case .assets: "building.columns"
            }
        }
    }
    
    private let question = "Where did my money go last month?"
    private let signInTime: TimeInterval = 180
    private let screenTime: TimeInterval = 30
    
    override func setUp() {
        continueAfterFailure = true
    }
    
    @MainActor
    func testScreenshots() throws {
        try signIn()
        shoot("01-subscriptions", tab: .expenses, settings: ["-paymentsSegment", "subscriptions"])
        shootAssistant("02-assistant")
        shoot("03-trends", tab: .trends)
        shoot("04-income", tab: .income, settings: ["-incomeSegment", "recurring"])
        shoot("05-goals", tab: .income, settings: ["-incomeSegment", "goals"])
        shoot("06-debts", tab: .assets, settings: ["-assetsSegment", "debts"])
        shoot("07-assets", tab: .assets, settings: ["-assetsSegment", "assets"])
        shoot("08-asset-journal", tab: .assets, settings: ["-assetsSegment", "assets"], row: "Rental studio")
        shoot("09-price-history", tab: .expenses, settings: ["-paymentsSegment", "subscriptions"], row: "Netflix")
        shoot("10-essentials", tab: .expenses, settings: ["-paymentsSegment", "bills"])
    }
}

// MARK: - Flow
extension ScreenshotTests {
    @MainActor
    private func signIn() throws {
        let environment = ProcessInfo.processInfo.environment
        let email = try XCTUnwrap(environment["DEMO_EMAIL"], "DEMO_EMAIL is missing")
        let password = try XCTUnwrap(environment["DEMO_PASSWORD"], "DEMO_PASSWORD is missing")
        
        XCUIDevice.shared.orientation = .portrait
        let app = launch(settings: ["-paymentsSegment", "subscriptions"])
        let start = app.buttons["Sign In"].firstMatch
        
        if start.waitForExistence(timeout: screenTime) {
            start.tap()
            enter(email, in: app.textFields.firstMatch)
            enter(password, in: app.secureTextFields.firstMatch)
            dismissPasswordPrompt(in: app)
        }
        
        XCTAssertTrue(waitForTabs(in: app), "Tabs did not appear")
        open(.expenses, in: app)
        XCTAssertTrue(row("Netflix", in: app).waitForExistence(timeout: signInTime), "Records did not arrive")
        settle(15)
        app.terminate()
    }
    
    @MainActor
    private func shoot(_ name: String, tab: Tab, settings: [String] = [], row: String? = nil) {
        let app = openApp(settings: settings)
        open(tab, in: app)
        
        if let row {
            tapRow(row, in: app)
        }
        
        shot(name)
        app.terminate()
    }
    
    @MainActor
    private func shootAssistant(_ name: String) {
        let app = openApp()
        open(.trends, in: app)
        tap(app.buttons["Assistant"].firstMatch, named: "Assistant", in: app)
        tapRow(question, in: app)
        shot(name)
        app.swipeDown()
        shot("\(name)-top")
        app.terminate()
    }
}

// MARK: - Helpers
extension ScreenshotTests {
    @MainActor
    private func launch(settings: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += [
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-theme", "dark",
            "-isBackgroundAnimated", "NO"
        ] + settings
        app.launch()
        return app
    }
    
    @MainActor
    private func openApp(settings: [String] = []) -> XCUIApplication {
        let app = launch(settings: settings)
        XCTAssertTrue(waitForTabs(in: app), "Tabs did not appear")
        settle(4)
        return app
    }
    
    @MainActor
    private func enter(_ text: String, in field: XCUIElement) {
        XCTAssertTrue(field.waitForExistence(timeout: screenTime), "Field did not appear")
        field.tap()
        settle()
        field.typeText(text + "\n")
        settle()
    }
    
    @MainActor
    private func dismissPasswordPrompt(in app: XCUIApplication) {
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        settle(8)
        [app, system].map { $0.buttons["Not Now"].firstMatch }.first { $0.exists }?.tap()
    }
    
    @MainActor
    private func waitForTabs(in app: XCUIApplication) -> Bool {
        let deadline = Date().addingTimeInterval(signInTime)
        
        while Date() < deadline {
            if tabButton(.expenses, in: app) != nil {
                return true
            }
            
            settle(1)
        }
        
        keepScreen(of: app)
        return false
    }
    
    @MainActor
    private func open(_ tab: Tab, in app: XCUIApplication) {
        guard let button = tabButton(tab, in: app) else {
            keepScreen(of: app)
            XCTFail("Tab \(tab.title) not found")
            return
        }
        
        button.tap()
        settle(3)
    }
    
    @MainActor
    private func tabButton(_ tab: Tab, in app: XCUIApplication) -> XCUIElement? {
        let candidates = [
            app.tabBars.buttons[tab.title].firstMatch,
            app.buttons[tab.symbol].firstMatch,
            app.buttons[tab.title].firstMatch
        ]
        return candidates.first { $0.exists }
    }
    
    @MainActor
    private func row(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }
    
    @MainActor
    private func tapRow(_ name: String, in app: XCUIApplication) {
        tap(row(name, in: app), named: name, in: app)
    }
    
    @MainActor
    private func tap(_ element: XCUIElement, named name: String, in app: XCUIApplication) {
        guard element.waitForExistence(timeout: screenTime) else {
            keepScreen(of: app)
            XCTFail("\(name) not found")
            return
        }
        
        element.tap()
        settle(3)
    }
    
    @MainActor
    private func shot(_ name: String) {
        settle()
        keep(XCTAttachment(screenshot: XCUIScreen.main.screenshot()), name: "dark-\(name)")
    }
    
    @MainActor
    private func keepScreen(of app: XCUIApplication) {
        keep(XCTAttachment(screenshot: XCUIScreen.main.screenshot()), name: "problem")
        keep(XCTAttachment(string: app.debugDescription), name: "problem-elements")
    }
    
    @MainActor
    private func keep(_ attachment: XCTAttachment, name: String) {
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
    
    private func settle(_ seconds: TimeInterval = 1.5) {
        Thread.sleep(forTimeInterval: seconds)
    }
}
