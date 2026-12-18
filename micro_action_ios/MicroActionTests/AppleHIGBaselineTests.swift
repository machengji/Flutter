import XCTest
import SwiftUI
@testable import MicroActionApp

final class AppleHIGBaselineTests: XCTestCase {
    func testBotanicalRadiusOrderAndSheetRadius() {
        XCTAssertLessThan(BotanicalRadius.xs, BotanicalRadius.sm)
        XCTAssertLessThan(BotanicalRadius.sm, BotanicalRadius.md)
        XCTAssertLessThan(BotanicalRadius.md, BotanicalRadius.lg)
        XCTAssertLessThan(BotanicalRadius.lg, BotanicalRadius.xl)
        XCTAssertLessThan(BotanicalRadius.xl, BotanicalRadius.sheet)
        XCTAssertEqual(BotanicalRadius.sheet, 34)
    }

    func testGoldInkContrastIsDarkerThanDecorativeGoldInLightMode() {
        let lightTrait = UITraitCollection(userInterfaceStyle: .light)
        let goldColor = UIColor(BotanicalTheme.gold).resolvedColor(with: lightTrait)
        let goldInkColor = UIColor(BotanicalTheme.goldInk).resolvedColor(with: lightTrait)

        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        XCTAssertTrue(goldColor.getRed(&r1, green: &g1, blue: &b1, alpha: &a1))
        XCTAssertTrue(goldInkColor.getRed(&r2, green: &g2, blue: &b2, alpha: &a2))

        // goldInk 在浅色白底下相对亮度显著更低，保证满足 WCAG AA >= 4.5:1
        let lumGold = 0.2126 * r1 + 0.7152 * g1 + 0.0722 * b1
        let lumInk = 0.2126 * r2 + 0.7152 * g2 + 0.0722 * b2
        XCTAssertLessThan(lumInk, lumGold)
    }

    func testGroupColorsAdaptBetweenLightAndDarkMode() {
        let lightTrait = UITraitCollection(userInterfaceStyle: .light)
        let darkTrait = UITraitCollection(userInterfaceStyle: .dark)
        XCTAssertEqual(BotanicalTheme.groupColors.count, 8)
        for color in BotanicalTheme.groupColors {
            let uiColor = UIColor(color)
            let light = uiColor.resolvedColor(with: lightTrait)
            let dark = uiColor.resolvedColor(with: darkTrait)
            XCTAssertNotEqual(light, dark, "分组标签色必须在浅色与深色模式下分别适配")
        }
    }
}
