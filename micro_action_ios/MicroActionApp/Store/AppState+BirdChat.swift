import Foundation

// MARK: - Build 25：小圆雀真正多轮自由对话引擎（彻底去公式化、严格零兜底）

extension AppState {
    /// 小圆雀自由对话返回结果（严格区分真实 AI 多轮回复与未配置 AI 时的本地自然陪伴）
    struct BirdCompanionChatOutcome: Equatable {
        let replyText: String
        let suggestedStep: String?
        let matchedPlanId: String?
        let isFromAi: Bool
        let aiErrorHint: String?
    }

    func requestBirdCompanionChat(
        history: [(isUser: Bool, text: String)],
        userText: String
    ) async -> BirdCompanionChatOutcome {
        let trimmed = userText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return BirdCompanionChatOutcome(
                replyText: "我在这儿听着呢，想说什么都可以直接发给我。",
                suggestedStep: nil,
                matchedPlanId: nil,
                isFromAi: false,
                aiErrorHint: nil
            )
        }

        let ongoing = topLevelOngoingPlans
        let habitContextText = compactHabitContextSummary()
        let emotionLabel: String? = activeManualSmartCheckIn.map { "\($0.title)（\($0.weatherLabel)）" }

        if isAiApiConfigured {
            do {
                let aiReply = try await deepSeek.chatWithBirdCompanion(
                    history: history,
                    userText: trimmed,
                    ongoingPlans: ongoing.map(\.name),
                    todayShines: todayShineCount,
                    currentEmotionLabel: emotionLabel,
                    habitContext: habitContextText
                )
                let matchedId = resolveMatchedPlanId(from: aiReply.matchedPlanName, in: ongoing)
                return BirdCompanionChatOutcome(
                    replyText: aiReply.replyText,
                    suggestedStep: aiReply.suggestedStep,
                    matchedPlanId: matchedId,
                    isFromAi: true,
                    aiErrorHint: nil
                )
            } catch {
                // 严格零兜底：已配置 AI 接口时失败如实返回错误提示与重试入口，绝不拿本地话术冒充 AI 回复
                return BirdCompanionChatOutcome(
                    replyText: "",
                    suggestedStep: nil,
                    matchedPlanId: nil,
                    isFromAi: true,
                    aiErrorHint: "刚刚没连上，再试一次就好（\(error.localizedDescription)）"
                )
            }
        }

        return buildLocalCompanionChatOutcome(
            history: history,
            userText: trimmed
        )
    }

    private func resolveMatchedPlanId(from name: String?, in ongoing: [PlanItem]) -> String? {
        guard let rawName = name?.trimmingCharacters(in: .whitespacesAndNewlines),
              !rawName.isEmpty else {
            return nil
        }
        if let exact = ongoing.first(where: { $0.name == rawName }) {
            return exact.id
        }
        let normalizedTarget = rawName.replacingOccurrences(of: " ", with: "")
        if let compactMatch = ongoing.first(where: {
            $0.name.replacingOccurrences(of: " ", with: "") == normalizedTarget
        }) {
            return compactMatch.id
        }
        return nil
    }

    /// 仅在未配置个人 AI 接口时使用：去模板化、覆盖开心分享 / 闲聊 / 疲惫 / 委屈 / 卡壳的本地自然陪伴
    private func buildLocalCompanionChatOutcome(
        history: [(isUser: Bool, text: String)],
        userText: String
    ) -> BirdCompanionChatOutcome {
        let variantSeed = abs(history.count * 31 + userText.unicodeScalars.reduce(0) { $0 &+ Int($1.value) })

        // 1. 开心 / 好消息 / 小确幸：真心一起高兴并顺着聊细节，绝不硬塞任务
        let joyfulKeywords = ["开心", "高兴", "不错", "顺手", "顺利", "好消息", "哈哈", "好吃", "晴", "爽", "小确幸", "喜欢", "舒服", "很棒", "搞定"]
        if joyfulKeywords.contains(where: { userText.contains($0) }) {
            let replies = [
                "听起来今天心情真不错呀！是什么事让你觉得这么轻快？快展开跟我讲讲细节，我也想沾沾这股好风。",
                "太好了，听到你这么说我都替你松了口气、跟着扬起嘴角了。今天这份好心情，最让你回味的是哪一小段？",
                "这种难得轻盈舒展的时刻真的很珍贵呢。不用急着赶下一件事，先好好享受一会儿——刚才发生了什么好玩的事吗？"
            ]
            return BirdCompanionChatOutcome(
                replyText: replies[variantSeed % replies.count],
                suggestedStep: nil,
                matchedPlanId: nil,
                isFromAi: false,
                aiErrorHint: nil
            )
        }

        // 2. 随口闲聊 / 发呆 / 打招呼：轻松接话，有来有往
        let casualKeywords = ["随便聊聊", "聊聊", "闲聊", "无聊", "发呆", "在吗", "你好", "哈喽", "嗨", "干嘛", "吃什么", "摸鱼"]
        if casualKeywords.contains(where: { userText.contains($0) }) {
            let replies = [
                "在呀，刚停在窗台边晒了一会儿太阳。你现在是在忙里偷闲，还是刚结束一段事想放空一下？",
                "随时奉陪。不用找什么正经话题，想到哪儿就说到哪儿——比如今天有没有遇见什么有趣的小插曲，或者一会儿打算吃点什么？",
                "那我们就慢悠悠地闲聊一会儿。今天从早到现在，有没有哪一瞬间让你觉得“还挺舒服的”？"
            ]
            return BirdCompanionChatOutcome(
                replyText: replies[variantSeed % replies.count],
                suggestedStep: nil,
                matchedPlanId: nil,
                isFromAi: false,
                aiErrorHint: nil
            )
        }

        // 3. 委屈 / 难过 / 低落：认真接住重量，绝不催行动
        let sadKeywords = ["难过", "委屈", "想哭", "低落", "伤心", "崩溃", "难受", "心累", "孤单"]
        if sadKeywords.contains(where: { userText.contains($0) }) {
            let replies = [
                "听得出你现在心里沉甸甸的。委屈或者难过的时候真的不用急着讲道理、更不用勉强自己马上好起来。如果愿意的话，可以慢慢跟我说说刚刚发生了什么，不想细说也没关系，我就在这儿陪你待一会儿。",
                "先别硬撑了，把这份重重的情绪放下来喘口气吧。心情就像天上的云和雨，一阵阵路过很正常，不是你的错。今天有没有哪件事最让你觉得硌得慌？"
            ]
            return BirdCompanionChatOutcome(
                replyText: replies[variantSeed % replies.count],
                suggestedStep: nil,
                matchedPlanId: nil,
                isFromAi: false,
                aiErrorHint: nil
            )
        }

        // 4. 疲惫 / 电量低 / 不想动：允许身体歇着，不硬塞任务
        let tiredKeywords = ["累", "不想动", "困", "电量", "疲惫", "耗尽", "没劲", "好乏"]
        if tiredKeywords.contains(where: { userText.contains($0) }) {
            let replies = [
                "累到不想动的时候，其实是身体在很诚实地提醒你要省电了。这会儿什么都不做、靠在椅子上发会儿呆也完全合理，不用觉得亏欠了什么。是今天连轴转太久了，还是最近没睡踏实？",
                "电量见底就别跟自己较劲啦，先让肩膀和眼睛都松下来。哪怕就喝口温水、闭眼歇三分钟，也是在好好照顾自己。"
            ]
            return BirdCompanionChatOutcome(
                replyText: replies[variantSeed % replies.count],
                suggestedStep: nil,
                matchedPlanId: nil,
                isFromAi: false,
                aiErrorHint: nil
            )
        }

        // 5. 事情太多 / 脑子乱 / 卡住不知从哪开始：减负对话，仅当真实存在最轻愿望时附带 1 条可选小步
        let overloadKeywords = ["太多", "做不完", "脑子很乱", "很乱", "卡住", "怎么开始", "拖延", "焦虑", "慌", "头大"]
        if overloadKeywords.contains(where: { userText.contains($0) }) {
            let replies = [
                "一堆事同时挤在脑子里的时候，换谁都会觉得发怵。咱们先不急着把整张清单都搬空，把眼前那些杂音先挡在门外，只挑手里最轻、最不费劲的一丁点试试水温就行。",
                "头绪一团乱麻的时候，往往不是事情本身有多难，而是大脑想一口气算完所有步骤。你不用现在就把全部都理清，先只看眼前最小的那一口就好。"
            ]
            if let lightest = lowEnergyLeafCandidates.first {
                let topId = topLevelPlanId(for: lightest.id)
                return BirdCompanionChatOutcome(
                    replyText: replies[variantSeed % replies.count],
                    suggestedStep: "先看一眼「\(lightest.name)」，只试 30 秒水温",
                    matchedPlanId: topId,
                    isFromAi: false,
                    aiErrorHint: nil
                )
            }
            return BirdCompanionChatOutcome(
                replyText: replies[variantSeed % replies.count],
                suggestedStep: nil,
                matchedPlanId: nil,
                isFromAi: false,
                aiErrorHint: nil
            )
        }

        // 6. 其他自由倾诉 / 日常聊天：自然倾听与回应，不强推任务
        let openReplies = [
            "嗯，我有在认真听。你现在对这件事最直接的感受是什么？不用顾虑条理，想到哪句就接着说哪句。",
            "听起来这件事在你心里绕了一会儿了。你想先纯吐槽发泄一下，还是想跟我一块儿慢慢捋一捋？",
            "明白你的意思了。顺着刚才说的，接下来你最在意或者最想先放轻松的部分是哪一块呀？"
        ]
        return BirdCompanionChatOutcome(
            replyText: openReplies[variantSeed % openReplies.count],
            suggestedStep: nil,
            matchedPlanId: nil,
            isFromAi: false,
            aiErrorHint: nil
        )
    }
}
