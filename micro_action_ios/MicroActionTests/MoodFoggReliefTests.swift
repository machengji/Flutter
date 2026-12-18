import XCTest
@testable import MicroActionApp

@MainActor
final class MoodFoggReliefTests: XCTestCase {
    private func makeTestContext() -> (
        state: AppState,
        defaults: UserDefaults,
        storeURL: URL,
        journalURL: URL
    ) {
        let id = UUID().uuidString
        let tempDir = FileManager.default.temporaryDirectory
        let storeURL = tempDir.appendingPathComponent("mood_relief_store_\(id).json")
        let journalURL = tempDir.appendingPathComponent("mood_relief_journal_\(id).json")
        let suiteName = "com.microaction.moodrelieftests.\(id)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        isolatedDefaults.removePersistentDomain(forName: suiteName)

        addTeardownBlock {
            isolatedDefaults.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: storeURL)
            try? FileManager.default.removeItem(at: journalURL)
        }

        let state = AppState(
            store: LocalStoreService(customURL: storeURL),
            defaults: isolatedDefaults,
            preloadNetwork: false,
            moodJournalStore: MoodJournalStoreService(customURL: journalURL)
        )
        return (state, isolatedDefaults, storeURL, journalURL)
    }

    // MARK: - 用例 1：MoodFoggLocalGuideEngine 推荐策略映射与空标签情景规则

    func testLocalGuideEngineStrategyRecommendationAndCopy() {
        // 空标签情景规则
        XCTAssertEqual(MoodFoggLocalGuideEngine.recommendedStrategy(emotion: .tired, reasonTags: []), .gentleRest)
        XCTAssertEqual(MoodFoggLocalGuideEngine.recommendedStrategy(emotion: .sad, reasonTags: []), .pearlHabit)
        XCTAssertEqual(MoodFoggLocalGuideEngine.recommendedStrategy(emotion: .anxious, reasonTags: []), .tinyMicroStep)
        XCTAssertEqual(MoodFoggLocalGuideEngine.recommendedStrategy(emotion: .tense, reasonTags: []), .untanglePrompt)
        XCTAssertEqual(MoodFoggLocalGuideEngine.recommendedStrategy(emotion: .calm, reasonTags: []), .tinyMicroStep)

        // 疲惫且含「累到没电了」优先走温和安顿，即便前面还有其他标签
        XCTAssertEqual(
            MoodFoggLocalGuideEngine.recommendedStrategy(
                emotion: .tired,
                reasonTags: [.overwhelmed, .drained]
            ),
            .gentleRest
        )

        // 非空标签按首标签 defaultStrategy 映射
        XCTAssertEqual(
            MoodFoggLocalGuideEngine.recommendedStrategy(emotion: .anxious, reasonTags: [.overwhelmed]),
            .tinyMicroStep
        )
        XCTAssertEqual(
            MoodFoggLocalGuideEngine.recommendedStrategy(emotion: .sad, reasonTags: [.rushedOrWronged]),
            .pearlHabit
        )
        XCTAssertEqual(
            MoodFoggLocalGuideEngine.recommendedStrategy(emotion: .tense, reasonTags: [.scrollingLoop]),
            .untanglePrompt
        )
        XCTAssertEqual(
            MoodFoggLocalGuideEngine.recommendedStrategy(emotion: .anxious, reasonTags: [.selfBlame]),
            .pearlHabit
        )
        XCTAssertEqual(
            MoodFoggLocalGuideEngine.recommendedStrategy(emotion: .calm, reasonTags: [.drained]),
            .gentleRest
        )
        XCTAssertEqual(
            MoodFoggLocalGuideEngine.recommendedStrategy(emotion: .sad, reasonTags: [.vagueHeavy]),
            .gentleRest
        )

        // 四招引导文案与胶囊均非空
        for strategy in MoodFoggStrategy.allCases {
            for emotion in SmartEmotionCheckIn.allCases {
                let copy = MoodFoggLocalGuideEngine.localGuideCopy(for: strategy, emotion: emotion)
                XCTAssertFalse(copy.anchorPlaceholder.isEmpty)
                XCTAssertFalse(copy.actionPlaceholder.isEmpty)
                XCTAssertFalse(copy.celebrationPlaceholder.isEmpty)
                XCTAssertGreaterThanOrEqual(copy.quickActionChips.count, 3)
                XCTAssertGreaterThanOrEqual(copy.quickCelebrationChips.count, 3)
            }
        }
    }

    // MARK: - 用例 2：DeepSeekService.parseMoodFoggReliefResponse 严格校验与防伪洗白

    func testParseMoodFoggReliefResponseStrictValidation() throws {
        let service = DeepSeekService()

        // 1. 合法 JSON（含代码块包裹与数字策略索引）
        let validNumericJSON = """
        ```json
        {
          "e": "刚被人催得心头一紧，先缓一口气。",
          "l": 1,
          "a": "收到催促信息那一刻",
          "b": "双脚踩实地面呼气三秒",
          "c": "轻按胸口肯定自己稳住了",
          "t": ["先喝两口温水", "闭眼十秒钟", "被截断的第三条"]
        }
        ```
        """
        let parsedNumeric = try service.parseMoodFoggReliefResponse(validNumericJSON)
        XCTAssertEqual(parsedNumeric.empathy, "刚被人催得心头一紧，先缓一口气。")
        XCTAssertEqual(parsedNumeric.recommendedStrategy, .pearlHabit)
        XCTAssertEqual(parsedNumeric.anchorCue, "收到催促信息那一刻")
        XCTAssertEqual(parsedNumeric.tinyBehavior, "双脚踩实地面呼气三秒")
        XCTAssertEqual(parsedNumeric.celebrationCue, "轻按胸口肯定自己稳住了")
        XCTAssertEqual(parsedNumeric.alternativeSteps, ["先喝两口温水", "闭眼十秒钟"])

        // 2. 字符串策略索引 "4"（gentleRest）允许空锚点或哨兵锚点转 nil
        let validStringGentleJSON = """
        {"e":"电量真的见底了，先不用硬撑。","l":"4","a":"null","b":"靠在椅背闭眼歇三分钟","c":"对自己说辛苦啦","t":["无","喝一口温水","none"]}
        """
        let parsedString = try service.parseMoodFoggReliefResponse(validStringGentleJSON)
        XCTAssertEqual(parsedString.recommendedStrategy, .gentleRest)
        XCTAssertNil(parsedString.anchorCue)
        XCTAssertEqual(parsedString.alternativeSteps, ["喝一口温水"])

        // 3. 缺必填字段抛 invalidJSON
        let missingFieldCases = [
            #"{"l":2,"a":"坐到桌前","b":"打开文档","c":"点头微笑"}"#,
            #"{"e":"有点乱","l":2,"a":"坐到桌前","c":"点头微笑"}"#,
            #"{"e":"有点乱","l":2,"a":"坐到桌前","b":"打开文档"}"#
        ]
        for raw in missingFieldCases {
            XCTAssertThrowsError(try service.parseMoodFoggReliefResponse(raw)) { error in
                guard case DeepSeekService.ServiceError.invalidJSON = error else {
                    XCTFail("期望 invalidJSON，实际为 \(error)")
                    return
                }
            }
        }

        // 4. pearlHabit (1) 与 untanglePrompt (3) 缺 a 或 a 为哨兵词时必抛 invalidJSON
        let missingAnchorForStrategy1And3 = [
            #"{"e":"心里闷","l":1,"b":"深呼吸三次","c":"抱抱自己"}"#,
            #"{"e":"心里闷","l":"1","a":"null","b":"深呼吸三次","c":"抱抱自己"}"#,
            #"{"e":"刷停不下来","l":3,"a":"无","b":"把手机放远一点","c":"舒展肩膀"}"#,
            #"{"e":"刷停不下来","l":"3","a":"none","b":"把手机放远一点","c":"舒展肩膀"}"#
        ]
        for raw in missingAnchorForStrategy1And3 {
            XCTAssertThrowsError(try service.parseMoodFoggReliefResponse(raw)) { error in
                guard case DeepSeekService.ServiceError.invalidJSON = error else {
                    XCTFail("期望策略 1/3 缺锚点抛 invalidJSON，实际为 \(error)")
                    return
                }
            }
        }

        // 5. "null" / "无" / "none" 哨兵词拦截必填项
        let sentinelCases = [
            #"{"e":"null","l":2,"b":"打开一页","c":"微笑"}"#,
            #"{"e":"先喘口气","l":2,"b":"无","c":"微笑"}"#,
            #"{"e":"先喘口气","l":2,"b":"打开一页","c":"none"}"#
        ]
        for raw in sentinelCases {
            XCTAssertThrowsError(try service.parseMoodFoggReliefResponse(raw)) { error in
                guard case DeepSeekService.ServiceError.invalidJSON = error else {
                    XCTFail("期望哨兵词抛 invalidJSON，实际为 \(error)")
                    return
                }
            }
        }

        // 6. 策略越界（0 / 5 / 非法字符串）抛 invalidJSON
        let outOfRangeCases = [
            #"{"e":"先停一下","l":0,"b":"喝温水","c":"不错"}"#,
            #"{"e":"先停一下","l":5,"b":"喝温水","c":"不错"}"#,
            #"{"e":"先停一下","l":"9","b":"喝温水","c":"不错"}"#
        ]
        for raw in outOfRangeCases {
            XCTAssertThrowsError(try service.parseMoodFoggReliefResponse(raw)) { error in
                guard case DeepSeekService.ServiceError.invalidJSON = error else {
                    XCTFail("期望越界策略抛 invalidJSON，实际为 \(error)")
                    return
                }
            }
        }

        // 7. 禁用 Emoji 自动清洗（且若整字段只有禁用 Emoji 则判空抛错）
        let dirtyEmojiJSON = """
        {"e":"\u{2728}先抱抱委屈的自己\u{1F525}","l":2,"a":"\u{2B50}坐下时","b":"\u{1F389}写下一行标题\u{1F440}","c":"\u{1F31F}竖起大拇指\u{1F38A}","t":["\u{2605}只看一分钟","\u{1F4AB}"]}
        """
        let cleaned = try service.parseMoodFoggReliefResponse(dirtyEmojiJSON)
        XCTAssertEqual(cleaned.empathy, "先抱抱委屈的自己")
        XCTAssertEqual(cleaned.anchorCue, "坐下时")
        XCTAssertEqual(cleaned.tinyBehavior, "写下一行标题")
        XCTAssertEqual(cleaned.celebrationCue, "竖起大拇指")
        XCTAssertEqual(cleaned.alternativeSteps, ["只看一分钟"])

        let onlyEmojiBodyJSON = "{\"e\":\"先停下\",\"l\":2,\"b\":\"\u{2728}\u{1F525}\",\"c\":\"微笑\"}"
        XCTAssertThrowsError(try service.parseMoodFoggReliefResponse(onlyEmojiBodyJSON)) { error in
            guard case DeepSeekService.ServiceError.invalidJSON = error else {
                XCTFail("期望全禁用符号字段抛 invalidJSON，实际为 \(error)")
                return
            }
        }
    }

    // MARK: - 用例 3：私密加密落盘隔离 + 备份/Defaults 零泄露 + AI 严格门禁

    func testPrivateStoreIsolationAndAiStrictGuards() async throws {
        let ctx = makeTestContext()
        let state = ctx.state

        // 1. 独立 MoodJournalStoreService 写入 / 读取 / 清空
        let directStore = MoodJournalStoreService(customURL: ctx.journalURL)
        let e1 = MoodReliefJournalEntry(
            id: "j-old",
            createdAtMs: 1_700_000_000_000,
            emotion: .sad,
            reasonTags: [.selfBlame],
            reasonText: "PRIVATE_DIRECT_OLD",
            linkedAssetKind: .recordOnly
        )
        let e2 = MoodReliefJournalEntry(
            id: "j-new",
            createdAtMs: 1_700_000_010_000,
            emotion: .tired,
            reasonTags: [.drained],
            reasonText: "PRIVATE_DIRECT_NEW",
            linkedAssetKind: .celebrationOnly
        )
        directStore.save([e1, e2])
        let reloadedDirect = MoodJournalStoreService(customURL: ctx.journalURL).load()
        XCTAssertEqual(reloadedDirect.map(\.id), ["j-new", "j-old"])
        directStore.clear()
        XCTAssertTrue(MoodJournalStoreService(customURL: ctx.journalURL).load().isEmpty)

        // 2. 通过 AppState 写入带特征标记与 aiResult 的手记，验证 exportBackupJSON 与 UserDefaults 绝不泄露
        let secretText = "PRIVATE_MOOD_SECRET_TEXT_9981"
        let secretAnchor = "PRIVATE_ANCHOR_CUE_9981"
        let secretStep = "PRIVATE_TINY_STEP_9981"
        let secretAiEmpathy = "PRIVATE_AI_EMPATHY_9981"
        _ = state.commitMoodFoggRelief(
            emotion: .sad,
            reasonTags: [.rushedOrWronged],
            reasonText: secretText,
            strategy: .gentleRest,
            anchorCue: secretAnchor,
            tinyAction: secretStep,
            aiResult: AiMoodFoggReliefResult(
                empathy: secretAiEmpathy,
                recommendedStrategy: .gentleRest,
                anchorCue: nil,
                tinyBehavior: secretStep,
                celebrationCue: "轻轻抱住自己",
                alternativeSteps: []
            )
        )
        XCTAssertEqual(state.moodJournalEntries.count, 1)

        let backupJSON = try state.exportBackupJSON()
        XCTAssertFalse(backupJSON.contains(secretText))
        XCTAssertFalse(backupJSON.contains(secretAnchor))
        XCTAssertFalse(backupJSON.contains(secretStep))
        XCTAssertFalse(backupJSON.contains(secretAiEmpathy))
        XCTAssertFalse(backupJSON.contains("moodJournal"))

        let defaultsDict = ctx.defaults.dictionaryRepresentation()
        for (key, value) in defaultsDict {
            let lowerKey = key.lowercased()
            XCTAssertFalse(lowerKey.contains("moodjournal"), "UserDefaults 绝不应出现手记键名：\(key)")
            XCTAssertFalse(lowerKey.contains("moodrelief"), "UserDefaults 绝不应出现手记键名：\(key)")
            let desc = String(describing: value)
            XCTAssertFalse(desc.contains(secretText), "UserDefaults 绝不应包含手记正文")
            XCTAssertFalse(desc.contains(secretAnchor), "UserDefaults 绝不应包含手记锚点")
        }

        // 3. requestAiMoodFoggRelief 严格门禁：未配 Key / 关开关 / 空原因均严格拒绝
        let previousAiConfig = AiApiConfig.load()
        addTeardownBlock {
            if previousAiConfig.baseURL.isEmpty && previousAiConfig.apiKey.isEmpty && previousAiConfig.model.isEmpty {
                AiApiConfig.clear()
            } else {
                previousAiConfig.save()
            }
        }

        // 3a. 未配 Key 拒绝
        AiApiConfig.clear()
        if !state.isAiApiConfigured {
            let noKeyResult = await state.requestAiMoodFoggRelief(
                emotion: .sad,
                reasonTags: [.selfBlame],
                reasonText: "今天觉得不够好"
            )
            switch noKeyResult {
            case .success:
                XCTFail("未配置 API Key 时严禁放行 AI 请求")
            case .failure(let err):
                if case DeepSeekService.ServiceError.missingApiKey = err {
                    // expected
                } else {
                    XCTFail("期望 missingApiKey，实际为 \(err)")
                }
            }
        }

        // 3b. 配好 Key 但智能增强总开关关闭时拒绝
        AiApiConfig(baseURL: "https://api.deepseek.com/chat/completions", apiKey: "sk-test-unit-only", model: "deepseek-chat").save()
        state.setAiSmartEnhancementEnabled(false)
        let disabledResult = await state.requestAiMoodFoggRelief(
            emotion: .sad,
            reasonTags: [.selfBlame],
            reasonText: "今天觉得不够好"
        )
        switch disabledResult {
        case .success:
            XCTFail("AI 智能增强关闭时严禁发起请求")
        case .failure(let err):
            let nsErr = err as NSError
            XCTAssertEqual(nsErr.code, 403)
        }

        // 3c. 打开开关但原因为空（无标签且空白文本）严格拒绝
        state.setAiSmartEnhancementEnabled(true)
        let emptyReasonResult = await state.requestAiMoodFoggRelief(
            emotion: .anxious,
            reasonTags: [],
            reasonText: "   \n  "
        )
        switch emptyReasonResult {
        case .success:
            XCTFail("空原因严禁发送 AI 请求")
        case .failure(let err):
            if case DeepSeekService.ServiceError.emptyResponse = err {
                // expected
            } else {
                XCTFail("期望 emptyResponse，实际为 \(err)")
            }
        }
    }

    // MARK: - 用例 4：commitMoodFoggRelief 覆盖四大福格策略及防越界保护

    func testCommitMoodFoggReliefAllFourStrategies() {
        let ctx = makeTestContext()
        let state = ctx.state
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for habit in state.habits { state.deleteHabit(id: habit.id) }

        // 策略① .pearlHabit：建珍珠锚点 + 保留定制 celebrationCue + 组合 emotionTag 命中匹配
        let customCelebration = "轻抚胸口谢谢自己稳稳接住"
        let pearlOutcome = state.commitMoodFoggRelief(
            emotion: .tense,
            reasonTags: [.rushedOrWronged],
            reasonText: "突然被连环催进度",
            strategy: .pearlHabit,
            anchorCue: "收到催促消息心里一紧时",
            tinyAction: "双脚踩地慢呼气三秒",
            celebrationCue: customCelebration
        )
        XCTAssertEqual(pearlOutcome.entry.linkedAssetKind, .pearlAnchor)
        let anchorId = pearlOutcome.entry.linkedAssetId
        XCTAssertNotNil(anchorId)
        let createdAnchor = state.anchors.first(where: { $0.id == anchorId })
        XCTAssertNotNil(createdAnchor)
        XCTAssertTrue(createdAnchor?.effectiveIsPearlAnchor ?? false)
        XCTAssertEqual(createdAnchor?.lifeCueAction, "收到催促消息心里一紧时")
        XCTAssertEqual(createdAnchor?.pearlEmotionTag, "紧绷·被人催/委屈")

        // 验证关联习惯保留了定制 celebrationCue
        let linkedHabitId = createdAnchor?.habitIds.first
        let linkedHabit = state.habits.first(where: { $0.id == linkedHabitId })
        XCTAssertEqual(linkedHabit?.celebrationCue, customCelebration)

        // 验证与 EmotionWeatherCareCard 同款的 matchingPearlAnchor 匹配逻辑实测命中
        let pearls = state.anchors.filter { $0.effectiveIsPearlAnchor }
        let matchedForTense = pearls.first(where: { anchor in
            if let tag = anchor.trimmedPearlEmotionTag {
                return tag.contains(SmartEmotionCheckIn.tense.shortTitle)
                    || SmartEmotionCheckIn.tense.title.contains(tag)
            }
            return false
        })
        XCTAssertEqual(matchedForTense?.id, createdAnchor?.id)

        // 策略① 缺 anchorCue 时绝不伪造锚点，安全回退为仅记录手记
        let invalidPearl = state.commitMoodFoggRelief(
            emotion: .sad,
            reasonTags: [.selfBlame],
            reasonText: "有点难受",
            strategy: .pearlHabit,
            anchorCue: "   ",
            tinyAction: "喝水"
        )
        XCTAssertEqual(invalidPearl.entry.linkedAssetKind, .recordOnly)
        XCTAssertNotNil(invalidPearl.feedbackHint)

        // 策略② .tinyMicroStep：completeImmediately = true
        let planCountBeforeImmediate = state.plans.count
        let immediateOutcome = state.commitMoodFoggRelief(
            emotion: .anxious,
            reasonTags: [.overwhelmed],
            reasonText: "文件太多不敢点开",
            strategy: .tinyMicroStep,
            tinyAction: "先只打开目标文件夹看一眼",
            completeImmediately: true
        )
        XCTAssertEqual(immediateOutcome.entry.linkedAssetKind, .immediateMicroStepDone)
        XCTAssertNil(immediateOutcome.entry.linkedAssetId)
        XCTAssertEqual(state.plans.count, planCountBeforeImmediate)

        // 策略② .tinyMicroStep：targetPlanId 有效 -> 挂载为该愿望的子步
        let parentPlan = state.addPlan(name: "整理季度报销单", isEasyToHandle: true)!
        let subStepOutcome = state.commitMoodFoggRelief(
            emotion: .anxious,
            reasonTags: [.overwhelmed],
            reasonText: "单据太多",
            strategy: .tinyMicroStep,
            tinyAction: "先挑出今天刚开的一张发票",
            targetPlanId: parentPlan.id,
            completeImmediately: false
        )
        XCTAssertEqual(subStepOutcome.entry.linkedAssetKind, .subPlan)
        let subId = subStepOutcome.entry.linkedAssetId
        XCTAssertNotNil(subId)
        XCTAssertTrue(state.directSubPlans(of: parentPlan.id).contains(where: { $0.id == subId }))

        // 策略② .tinyMicroStep：targetPlanId 无效 -> 绝不孤立建顶层愿望
        let planCountBeforeInvalidTarget = state.plans.count
        let invalidTargetOutcome = state.commitMoodFoggRelief(
            emotion: .anxious,
            reasonTags: [.overwhelmed],
            reasonText: "测试无效父任务",
            strategy: .tinyMicroStep,
            tinyAction: "写下一行笔记",
            targetPlanId: "non-existent-plan-id-999",
            completeImmediately: false
        )
        XCTAssertEqual(invalidTargetOutcome.entry.linkedAssetKind, .recordOnly)
        XCTAssertNil(invalidTargetOutcome.entry.linkedAssetId)
        XCTAssertEqual(state.plans.count, planCountBeforeInvalidTarget)
        XCTAssertNotNil(invalidTargetOutcome.feedbackHint)

        // 策略② .tinyMicroStep：今日小木盘满槽（light 容量 3）时落入温室且不超容量上限
        state.setDailyEnergyLevel(.light)
        let todayKey = state.todayDayKey()
        XCTAssertEqual(state.placePlanOnTodayDesk(id: parentPlan.id), .placed)
        let p2 = state.addPlan(name: "桌游槽位2", isEasyToHandle: true, deskDateKey: todayKey)!
        let p3 = state.addPlan(name: "桌游槽位3", isEasyToHandle: true, deskDateKey: todayKey)!
        XCTAssertEqual(state.todayDeskPlans.count, state.todayDeskCapacity)
        XCTAssertTrue(state.todayDeskPlans.contains(where: { $0.id == p2.id }))
        XCTAssertTrue(state.todayDeskPlans.contains(where: { $0.id == p3.id }))

        let overflowOutcome = state.commitMoodFoggRelief(
            emotion: .anxious,
            reasonTags: [.overwhelmed],
            reasonText: "还有一件小事",
            strategy: .tinyMicroStep,
            tinyAction: "顺手列两行清单",
            targetPlanId: nil,
            completeImmediately: false
        )
        XCTAssertEqual(overflowOutcome.entry.linkedAssetKind, .plan)
        XCTAssertNotNil(overflowOutcome.feedbackHint)
        XCTAssertEqual(state.todayDeskPlans.count, state.todayDeskCapacity)
        let overflowPlan = state.plans.first(where: { $0.id == overflowOutcome.entry.linkedAssetId })
        XCTAssertNotNil(overflowPlan)
        XCTAssertNil(overflowPlan?.deskDateKey)

        // 策略③ .untanglePrompt：缺 anchorCue 时 triggerPrompt == "" 且正常创建 OldKnotRecord
        let knotOutcome = state.commitMoodFoggRelief(
            emotion: .tense,
            reasonTags: [.scrollingLoop],
            reasonText: "停不下来刷视频",
            strategy: .untanglePrompt,
            anchorCue: nil,
            tinyAction: "把手机反扣放到客厅充半小时"
        )
        XCTAssertEqual(knotOutcome.entry.linkedAssetKind, .oldKnot)
        let createdKnot = state.oldKnots.first(where: { $0.id == knotOutcome.entry.linkedAssetId })
        XCTAssertNotNil(createdKnot)
        XCTAssertEqual(createdKnot?.triggerPrompt, "")
        XCTAssertEqual(createdKnot?.actionPlan, "把手机反扣放到客厅充半小时")
        XCTAssertEqual(createdKnot?.strategy, .removePrompt)

        // 策略④ .gentleRest + syncMoodSignalIfChangedForJournal 更新 calmOverrideUntilMs
        let fixedNow = Date()
        _ = state.commitMoodFoggRelief(
            emotion: .calm,
            reasonTags: [.vagueHeavy],
            reasonText: "缓过来了",
            strategy: .gentleRest,
            switchToLowEnergy: false,
            now: fixedNow
        )
        XCTAssertNotNil(state.calmOverrideUntilMs)
        XCTAssertTrue(state.smartSignals.contains { $0.kind == .manualCalm })

        let restOutcome = state.commitMoodFoggRelief(
            emotion: .tired,
            reasonTags: [.drained],
            reasonText: "真的累了想歇会儿",
            strategy: .gentleRest,
            tinyAction: "去洗把温水脸",
            switchToLowEnergy: true,
            now: fixedNow.addingTimeInterval(5)
        )
        XCTAssertEqual(restOutcome.entry.linkedAssetKind, .celebrationOnly)
        XCTAssertEqual(state.dailyEnergyLevel, .low)
        XCTAssertNil(state.calmOverrideUntilMs)
        XCTAssertEqual(state.smartSignals.filter { $0.kind == .manualTired }.count, 1)

        // 同日同情绪再次记录不重复写入信号
        _ = state.commitMoodFoggRelief(
            emotion: .tired,
            reasonTags: [.drained],
            reasonText: "还是有点累",
            strategy: .gentleRest,
            now: fixedNow.addingTimeInterval(15)
        )
        XCTAssertEqual(state.smartSignals.filter { $0.kind == .manualTired }.count, 1)
    }

    // MARK: - 用例 5：放晴标记、单条删除与全部清空（含加密文件持久化验证）

    func testMoodJournalBrightenedDeleteAndClear() {
        let ctx = makeTestContext()
        let state = ctx.state

        let now = Date()
        let first = state.commitMoodFoggRelief(
            emotion: .sad,
            reasonTags: [.selfBlame],
            reasonText: "第一条难过手记",
            strategy: nil,
            recordOnly: true,
            now: now
        ).entry
        let second = state.commitMoodFoggRelief(
            emotion: .tired,
            reasonTags: [.drained],
            reasonText: "第二条疲惫手记",
            strategy: .gentleRest,
            now: now.addingTimeInterval(10)
        ).entry

        XCTAssertEqual(state.moodJournalEntries.count, 2)
        XCTAssertNil(state.moodJournalEntries.first(where: { $0.id == first.id })?.afterMood)

        // 标记后来放晴了
        let brightenAt = now.addingTimeInterval(600)
        state.markMoodJournalBrightened(id: first.id, afterMood: .calm, now: brightenAt)
        let updatedFirst = state.moodJournalEntries.first(where: { $0.id == first.id })
        XCTAssertEqual(updatedFirst?.afterMood, .calm)
        XCTAssertEqual(updatedFirst?.afterUpdatedAtMs, Int64(brightenAt.timeIntervalSince1970 * 1000))

        // 重建 AppState 验证磁盘持久化同步
        let reopenedState = AppState(
            store: LocalStoreService(customURL: ctx.storeURL),
            defaults: ctx.defaults,
            preloadNetwork: false,
            moodJournalStore: MoodJournalStoreService(customURL: ctx.journalURL)
        )
        XCTAssertEqual(reopenedState.moodJournalEntries.count, 2)
        XCTAssertEqual(
            reopenedState.moodJournalEntries.first(where: { $0.id == first.id })?.afterMood,
            .calm
        )

        // 删除单条
        state.deleteMoodJournalEntry(id: first.id)
        XCTAssertEqual(state.moodJournalEntries.map(\.id), [second.id])
        XCTAssertEqual(MoodJournalStoreService(customURL: ctx.journalURL).load().map(\.id), [second.id])

        // 清空全部（含内存 AI 缓存）
        state.aiMoodReliefMemoryCache["sample_key"] = AppState.AiMoodReliefMemoryEntry(
            result: AiMoodFoggReliefResult(
                empathy: "测试",
                recommendedStrategy: .gentleRest,
                anchorCue: nil,
                tinyBehavior: "歇息",
                celebrationCue: "很好",
                alternativeSteps: []
            ),
            ts: Int64(now.timeIntervalSince1970 * 1000)
        )
        state.clearAllMoodJournalEntries()
        XCTAssertTrue(state.moodJournalEntries.isEmpty)
        XCTAssertTrue(state.aiMoodReliefMemoryCache.isEmpty)
        XCTAssertTrue(MoodJournalStoreService(customURL: ctx.journalURL).load().isEmpty)
    }
}
