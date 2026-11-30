//
//  ScreenshotTests.swift
//  ZazunaUITests
//
//  Created by GE-Developer
//

import XCTest

final class ScreenshotTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = true
    }

    @MainActor
    func testDarkScreenshots() {
        capture(theme: "dark")
    }

    @MainActor
    func testLightScreenshots() {
        capture(theme: "light")
    }
}

// MARK: - Flow
extension ScreenshotTests {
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

    @MainActor
    private func capture(theme: String) {
        shoot("01-subscriptions", theme: theme, tab: .expenses, settings: ["-paymentsSegment", "subscriptions"])
        shoot("02-essentials", theme: theme, tab: .expenses, settings: ["-paymentsSegment", "bills"])
        shoot("03-payment-history", theme: theme, tab: .expenses, settings: ["-paymentsSegment", "bills"], row: "Rent")
        shoot("04-trends", theme: theme, tab: .trends)
        shoot("05-income", theme: theme, tab: .income, settings: ["-incomeSegment", "recurring"])
        shoot("06-goals", theme: theme, tab: .income, settings: ["-incomeSegment", "goals"])
        shoot("07-assets", theme: theme, tab: .assets)
        shoot("08-asset-journal", theme: theme, tab: .assets, row: "High-Yield Savings")
    }

    @MainActor
    private func shoot(_ name: String, theme: String, tab: Tab, settings: [String] = [], row: String? = nil) {
        let app = launch(theme: theme, settings: settings)
        open(tab, in: app)

        if let row {
            tapRow(row, in: app)
        }

        shot(name, theme: theme)
        app.terminate()
    }
}

// MARK: - Helpers
extension ScreenshotTests {
    @MainActor
    private func launch(theme: String, settings: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += [
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-theme", theme,
            "-isTestPremium", "YES",
            "-isBackgroundAnimated", "NO",
            "-isStatusBarHidden", "YES"
        ] + settings
        app.launch()
        XCTAssertTrue(waitForTabs(in: app))
        settle(2)
        return app
    }

    @MainActor
    private func waitForTabs(in app: XCUIApplication) -> Bool {
        let deadline = Date().addingTimeInterval(120)

        while Date() < deadline {
            if tabButton(.expenses, in: app) != nil {
                return true
            }

            settle(1)
        }

        return false
    }

    @MainActor
    private func open(_ tab: Tab, in app: XCUIApplication) {
        guard let button = tabButton(tab, in: app) else {
            XCTFail("Tab \(tab.title) not found")
            return
        }

        button.tap()
        settle()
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
    private func tapRow(_ name: String, in app: XCUIApplication) {
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        settle()
    }

    @MainActor
    private func shot(_ name: String, theme: String) {
        settle()
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "\(theme)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func settle(_ seconds: TimeInterval = 1.5) {
        Thread.sleep(forTimeInterval: seconds)
    }
}
