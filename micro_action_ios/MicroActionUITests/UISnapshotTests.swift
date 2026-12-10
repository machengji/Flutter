import XCTest

final class UISnapshotTests: XCTestCase {
    private struct SnapshotCase {
        let filename: String
        let scene: String
        let appearance: String
        let readyIdentifier: String
        let expectedTabLabel: String?
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testCaptureAllCoreScreens() throws {
        let env = ProcessInfo.processInfo.environment
        let hour = env["SNAPSHOT_HOUR"] ?? env["TEST_RUNNER_SNAPSHOT_HOUR"] ?? "14"
        let seed = env["SNAPSHOT_SEED"] ?? env["TEST_RUNNER_SNAPSHOT_SEED"] ?? "demo"

        let cases: [SnapshotCase] = [
            // 浅色模式（9 张）
            .init(filename: "01_plans_light", scene: "plans", appearance: "light", readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "愿望"),
            .init(filename: "02_habits_light", scene: "habits", appearance: "light", readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "习惯"),
            .init(filename: "03_anchors_light", scene: "anchors", appearance: "light", readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "锚点"),
            .init(filename: "04_insights_light", scene: "insights", appearance: "light", readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "洞察"),
            .init(filename: "05_welcome_envelope_light", scene: "welcome_envelope", appearance: "light", readyIdentifier: "ui_snapshot_ready_welcome_envelope", expectedTabLabel: nil),
            .init(filename: "06_welcome_letter_light", scene: "welcome_letter", appearance: "light", readyIdentifier: "ui_snapshot_ready_welcome_letter", expectedTabLabel: nil),
            .init(filename: "07_celebration_light", scene: "celebration", appearance: "light", readyIdentifier: "ui_snapshot_ready_celebration", expectedTabLabel: nil),
            .init(filename: "08_growth_tree_light", scene: "growth_tree", appearance: "light", readyIdentifier: "ui_snapshot_ready_growth_tree", expectedTabLabel: nil),
            .init(filename: "09_drawer_light", scene: "drawer", appearance: "light", readyIdentifier: "ui_snapshot_ready_drawer", expectedTabLabel: nil),

            // 深色模式（6 张）
            .init(filename: "10_plans_dark", scene: "plans", appearance: "dark", readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "愿望"),
            .init(filename: "11_habits_dark", scene: "habits", appearance: "dark", readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "习惯"),
            .init(filename: "12_anchors_dark", scene: "anchors", appearance: "dark", readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "锚点"),
            .init(filename: "13_insights_dark", scene: "insights", appearance: "dark", readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "洞察"),
            .init(filename: "14_celebration_dark", scene: "celebration", appearance: "dark", readyIdentifier: "ui_snapshot_ready_celebration", expectedTabLabel: nil),
            .init(filename: "15_welcome_letter_dark", scene: "welcome_letter", appearance: "dark", readyIdentifier: "ui_snapshot_ready_welcome_letter", expectedTabLabel: nil)
        ]

        for item in cases {
            captureScene(
                filename: item.filename,
                scene: item.scene,
                appearance: item.appearance,
                seed: seed,
                hour: hour,
                readyIdentifier: item.readyIdentifier,
                expectedTabLabel: item.expectedTabLabel
            )
        }
    }

    private func captureScene(
        filename: String,
        scene: String,
        appearance: String,
        seed: String,
        hour: String,
        readyIdentifier: String,
        expectedTabLabel: String?
    ) {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ui-snapshot",
            "-snapshot-scene", scene,
            "-snapshot-appearance", appearance,
            "-snapshot-seed", seed,
            "-snapshot-hour", hour
        ]
        app.launch()

        let readyElement = app.descendants(matching: .any)[readyIdentifier].firstMatch
        guard readyElement.waitForExistence(timeout: 12) else {
            app.terminate()
            XCTFail("页面 \(filename) 未在 12s 内就绪（未找到 \(readyIdentifier)）")
            return
        }

        if let tabLabel = expectedTabLabel {
            let tabButton = app.buttons[tabLabel]
            guard tabButton.waitForExistence(timeout: 5), tabButton.isSelected else {
                app.terminate()
                XCTFail("页面 \(filename) 未激活目标 Tab「\(tabLabel)」")
                return
            }
        }

        RunLoop.current.run(until: Date().addingTimeInterval(0.75))

        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(
            data: screenshot.pngRepresentation,
            uniformTypeIdentifier: "public.png"
        )
        attachment.name = filename
        attachment.lifetime = .keepAlways
        add(attachment)

        app.terminate()
    }
}
