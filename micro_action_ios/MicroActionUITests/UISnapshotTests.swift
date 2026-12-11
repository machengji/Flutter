import XCTest

final class UISnapshotTests: XCTestCase {
    private struct SnapshotCase {
        let filename: String
        let scene: String
        let appearance: String
        let seed: String
        let hour: String
        let readyIdentifier: String
        let expectedTabLabel: String?
        let settleSeconds: TimeInterval
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testCaptureAllCoreScreens() throws {
        let env = ProcessInfo.processInfo.environment
        let defaultHour = env["SNAPSHOT_HOUR"] ?? env["TEST_RUNNER_SNAPSHOT_HOUR"] ?? "14"
        let defaultSeed = env["SNAPSHOT_SEED"] ?? env["TEST_RUNNER_SNAPSHOT_SEED"] ?? "demo"

        let cases: [SnapshotCase] = [
            // 1. 主四屏浅色 + 深色（8 张）
            .init(filename: "01_plans_light", scene: "plans", appearance: "light", seed: defaultSeed, hour: defaultHour, readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "愿望", settleSeconds: 0.65),
            .init(filename: "02_habits_light", scene: "habits", appearance: "light", seed: defaultSeed, hour: defaultHour, readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "习惯", settleSeconds: 0.55),
            .init(filename: "03_anchors_light", scene: "anchors", appearance: "light", seed: defaultSeed, hour: defaultHour, readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "锚点", settleSeconds: 0.55),
            .init(filename: "04_insights_light", scene: "insights", appearance: "light", seed: defaultSeed, hour: defaultHour, readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "洞察", settleSeconds: 0.65),
            .init(filename: "05_plans_dark", scene: "plans", appearance: "dark", seed: defaultSeed, hour: defaultHour, readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "愿望", settleSeconds: 0.55),
            .init(filename: "06_habits_dark", scene: "habits", appearance: "dark", seed: defaultSeed, hour: defaultHour, readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "习惯", settleSeconds: 0.55),
            .init(filename: "07_anchors_dark", scene: "anchors", appearance: "dark", seed: defaultSeed, hour: defaultHour, readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "锚点", settleSeconds: 0.55),
            .init(filename: "08_insights_dark", scene: "insights", appearance: "dark", seed: defaultSeed, hour: defaultHour, readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "洞察", settleSeconds: 0.65),

            // 2. 清晨 / 暮色 / 空白态 / 低电量单事护盾（4 张）
            .init(filename: "09_plans_morning_light", scene: "plans", appearance: "light", seed: "demo", hour: "8", readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "愿望", settleSeconds: 0.65),
            .init(filename: "10_plans_dusk_light", scene: "plans", appearance: "light", seed: "demo", hour: "18.5", readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "愿望", settleSeconds: 0.65),
            .init(filename: "11_plans_empty_light", scene: "plans", appearance: "light", seed: "empty", hour: "14", readyIdentifier: "ui_snapshot_ready_main", expectedTabLabel: "愿望", settleSeconds: 0.60),
            .init(filename: "12_plans_low_energy_light", scene: "plans_low_energy", appearance: "light", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_low_energy_shield", expectedTabLabel: nil, settleSeconds: 0.60),

            // 3. 精装手帐收藏卡 2.0：5 频道 + 深色夜灯棉纸 + L3 里程碑 + 落印暖金态 + 三合一快录（9 张）
            .init(filename: "13_celebration_praise_light", scene: "celebration_praise", appearance: "light", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_celebration", expectedTabLabel: nil, settleSeconds: 0.60),
            .init(filename: "14_celebration_sweet_light", scene: "celebration_sweet", appearance: "light", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_celebration", expectedTabLabel: nil, settleSeconds: 0.55),
            .init(filename: "15_celebration_joke_light", scene: "celebration_joke", appearance: "light", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_celebration", expectedTabLabel: nil, settleSeconds: 0.55),
            .init(filename: "16_celebration_famous_light", scene: "celebration_famous", appearance: "light", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_celebration", expectedTabLabel: nil, settleSeconds: 0.55),
            .init(filename: "17_celebration_fortune_light", scene: "celebration_fortune", appearance: "light", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_celebration", expectedTabLabel: nil, settleSeconds: 0.55),
            .init(filename: "18_celebration_dark", scene: "celebration_praise", appearance: "dark", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_celebration", expectedTabLabel: nil, settleSeconds: 0.60),
            .init(filename: "19_celebration_l3_milestone_light", scene: "celebration_l3", appearance: "light", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_celebration", expectedTabLabel: nil, settleSeconds: 0.55),
            .init(filename: "20_celebration_stamped_light", scene: "celebration_stamped", appearance: "light", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_celebration", expectedTabLabel: nil, settleSeconds: 0.55),
            .init(filename: "21_quick_capture_light", scene: "quick_capture", appearance: "light", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_quick_capture", expectedTabLabel: nil, settleSeconds: 0.60),

            // 4. 成长树深浅 + 森林图鉴 + 久别零欠账软重启卡 + 60 秒自我关怀三步卡（5 张）
            .init(filename: "22_growth_tree_light", scene: "growth_tree", appearance: "light", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_growth_tree", expectedTabLabel: nil, settleSeconds: 0.70),
            .init(filename: "23_growth_tree_dark", scene: "growth_tree", appearance: "dark", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_growth_tree", expectedTabLabel: nil, settleSeconds: 0.65),
            .init(filename: "24_forest_gallery_light", scene: "forest_gallery", appearance: "light", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_gallery", expectedTabLabel: nil, settleSeconds: 0.65),
            .init(filename: "25_soft_reset_light", scene: "soft_reset", appearance: "light", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_soft_reset", expectedTabLabel: nil, settleSeconds: 0.60),
            .init(filename: "26_self_compassion_light", scene: "self_compassion", appearance: "light", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_compassion", expectedTabLabel: nil, settleSeconds: 0.60),

            // 5. 开局信封 / 信笺深浅 / 侧边抽屉 / 设置页 / 3D 展柜深色 / 实景启动页 / 小圆雀倾诉浮层（8 张，合计 34 张）
            .init(filename: "27_welcome_envelope_light", scene: "welcome_envelope", appearance: "light", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_welcome_envelope", expectedTabLabel: nil, settleSeconds: 0.65),
            .init(filename: "28_welcome_letter_light", scene: "welcome_letter", appearance: "light", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_welcome_letter", expectedTabLabel: nil, settleSeconds: 0.65),
            .init(filename: "29_welcome_letter_dark", scene: "welcome_letter", appearance: "dark", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_welcome_letter", expectedTabLabel: nil, settleSeconds: 0.65),
            .init(filename: "30_drawer_light", scene: "drawer", appearance: "light", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_drawer", expectedTabLabel: nil, settleSeconds: 0.60),
            .init(filename: "31_settings_light", scene: "settings", appearance: "light", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_settings", expectedTabLabel: nil, settleSeconds: 0.65),
            .init(filename: "32_forest_gallery_dark", scene: "forest_gallery", appearance: "dark", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_gallery", expectedTabLabel: nil, settleSeconds: 0.70),
            .init(filename: "33_launch_splash_light", scene: "launch_splash", appearance: "light", seed: "demo", hour: "8", readyIdentifier: "ui_snapshot_ready_launch_splash", expectedTabLabel: nil, settleSeconds: 0.60),
            .init(filename: "34_bird_companion_light", scene: "bird_companion", appearance: "light", seed: "demo", hour: "14", readyIdentifier: "ui_snapshot_ready_bird_companion", expectedTabLabel: nil, settleSeconds: 0.65)
        ]

        guard let first = cases.first else { return }
        let queuePayload = cases
            .map { "\($0.scene)|\($0.appearance)|\($0.seed)|\($0.hour)" }
            .joined(separator: ";")

        let app = XCUIApplication()
        app.launchEnvironment["SNAPSHOT_QUEUE"] = queuePayload
        app.launchArguments = [
            "-ui-snapshot",
            "-snapshot-scene", first.scene,
            "-snapshot-appearance", first.appearance,
            "-snapshot-seed", first.seed,
            "-snapshot-hour", first.hour
        ]
        app.launch()

        // 清除模拟器可能出现的系统权限弹窗，避免遮挡截图主体
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allowBtn = springboard.buttons["Allow"].firstMatch
        if allowBtn.waitForExistence(timeout: 1.0) {
            allowBtn.tap()
        }

        for (idx, item) in cases.enumerated() {
            var switched = (idx == 0)
            if idx > 0 {
                let advBtn = app.buttons["ui_snapshot_advance_btn"].firstMatch
                let ackElement = app.descendants(matching: .any)["ui_snapshot_ack_\(idx)"].firstMatch
                if advBtn.exists && advBtn.isHittable {
                    advBtn.tap()
                    switched = ackElement.waitForExistence(timeout: 4)
                }
                if !switched {
                    if #available(iOS 16.4, *) {
                        let urlStr = "microaction://snapshot?scene=\(item.scene)&appearance=\(item.appearance)&seed=\(item.seed)&hour=\(item.hour)&seq=\(idx)"
                        guard let routeURL = URL(string: urlStr) else {
                            XCTFail("构造快照路由 URL 失败: \(urlStr)")
                            continue
                        }
                        app.open(routeURL)
                        switched = ackElement.waitForExistence(timeout: 4)
                    }
                }
            }

            let readyElement = app.descendants(matching: .any)[item.readyIdentifier].firstMatch
            if !switched || !readyElement.waitForExistence(timeout: 8) {
                // 若模态层覆盖导致单进程路由未响应，则冷启动该场景并附带 seq 确保确定性
                app.terminate()
                app.launchEnvironment["SNAPSHOT_QUEUE"] = queuePayload
                app.launchArguments = [
                    "-ui-snapshot",
                    "-snapshot-scene", item.scene,
                    "-snapshot-appearance", item.appearance,
                    "-snapshot-seed", item.seed,
                    "-snapshot-hour", item.hour,
                    "-snapshot-batch-index", "\(idx)"
                ]
                app.launch()
                guard readyElement.waitForExistence(timeout: 12) else {
                    app.terminate()
                    XCTFail("页面 \(item.filename) 未在 12s 内就绪（未找到 \(item.readyIdentifier)）")
                    return
                }
            }

            if let tabLabel = item.expectedTabLabel {
                let tabButton = app.buttons[tabLabel]
                guard tabButton.waitForExistence(timeout: 5), tabButton.isSelected else {
                    XCTFail("页面 \(item.filename) 未激活目标 Tab「\(tabLabel)」")
                    return
                }
            }

            RunLoop.current.run(until: Date().addingTimeInterval(item.settleSeconds))

            let screenshot = XCUIScreen.main.screenshot()
            let attachment = XCTAttachment(
                data: screenshot.pngRepresentation,
                uniformTypeIdentifier: "public.png"
            )
            attachment.name = item.filename
            attachment.lifetime = .keepAlways
            add(attachment)
        }

        app.terminate()
    }
}
