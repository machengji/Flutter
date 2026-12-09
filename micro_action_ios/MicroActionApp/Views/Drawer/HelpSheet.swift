import SwiftUI
import UIKit

enum HelpJumpDestination: Equatable {
    case tab(MainTabView.ActiveTab)
    case growthTree
    case settings(SettingsSheet.SectionAnchor)
}

/// 商业级「真机实景聚光灯实战指南」使用帮助（9 大核心场景真机截图 + ①②③ 精准聚光灯标注 + 轻点看全屏原图 + 一键直达）
struct HelpSheet: View {
    var onJump: ((HelpJumpDestination) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss

    enum GestureOverlayKind {
        case none
        case tapPulse
        case swipeRight
    }

    struct SpotlightHotspot: Identifiable {
        let id: String
        let badge: String
        /// 相对真机展示图宽高的归一化位置 (0.0 ~ 1.0)
        let xRatio: CGFloat
        let yRatio: CGFloat
        let widthRatio: CGFloat
        let heightRatio: CGFloat
        let gesture: GestureOverlayKind
    }

    struct ScreenshotSpec {
        let assetName: String
        let fullAssetName: String
        let aspectRatio: CGFloat
        let hotspots: [SpotlightHotspot]
    }

    enum TaskMission: Int, CaseIterable, Identifiable {
        case breakBigGoal = 1
        case shrinkHabit = 2
        case bindAnchor = 3
        case celebrateStamp = 4
        case reviewInsight = 5
        case exportReport = 6
        case relaxAndCustom = 7
        case backupAndSync = 8
        case customAi = 9

        var id: Int { rawValue }

        var shortChip: String {
            switch self {
            case .breakBigGoal: return "1. 拆小目标"
            case .shrinkHabit: return "2. 养成习惯"
            case .bindAnchor: return "3. 生活锚点"
            case .celebrateStamp: return "4. 盖章庆祝"
            case .reviewInsight: return "5. 节奏洞察"
            case .exportReport: return "6. 拆解导出"
            case .relaxAndCustom: return "7. 放松与定制"
            case .backupAndSync: return "8. 备份与同步"
            case .customAi: return "9. 自定义 AI"
            }
        }

        var goalTag: String {
            switch self {
            case .breakBigGoal: return "指南 1 / 9 · 愿望页"
            case .shrinkHabit: return "指南 2 / 9 · 习惯页"
            case .bindAnchor: return "指南 3 / 9 · 锚点详情页"
            case .celebrateStamp: return "指南 4 / 9 · 庆祝海报页"
            case .reviewInsight: return "指南 5 / 9 · 洞察总览页"
            case .exportReport: return "指南 6 / 9 · 拆解与导出"
            case .relaxAndCustom: return "指南 7 / 9 · 放松与个性化"
            case .backupAndSync: return "指南 8 / 9 · 备份与苹果同步"
            case .customAi: return "指南 9 / 9 · 语料与自带 AI"
            }
        }

        var title: String {
            switch self {
            case .breakBigGoal: return "把卡住的大愿望，拆成 2 分钟微步骤"
            case .shrinkHabit: return "把难坚持的习惯，缩成 30 秒起步动作"
            case .bindAnchor: return "把行动挂到固定时刻，到点一键全部完成"
            case .celebrateStamp: return "拉动小芽火漆盖章，1 秒记住赢的感觉"
            case .reviewInsight: return "看懂节奏分与 12 周发光热力足迹"
            case .exportReport: return "展开四维得分拆解，一键生成周报或给 AI 复盘"
            case .relaxAndCustom: return "智能感知疲惫并降频打扰，自由定制庆祝画风"
            case .backupAndSync: return "本地 JSON 一键备份、苹果提醒日历同步与感官音效"
            case .customAi: return "切换语料库，直连 DeepSeek / 硅基流动个人接口"
            }
        }

        var screenshotSpec: ScreenshotSpec {
            switch self {
            case .breakBigGoal:
                return ScreenshotSpec(
                    assetName: "HelpDemo_1_Plan",
                    fullAssetName: "HelpDemo_1_Plan_Full",
                    aspectRatio: 1206.0 / 1140.0,
                    hotspots: [
                        SpotlightHotspot(id: "p1", badge: "1", xRatio: 0.100, yRatio: 0.481, widthRatio: 0.11, heightRatio: 0.11, gesture: .tapPulse),
                        SpotlightHotspot(id: "p2", badge: "2", xRatio: 0.500, yRatio: 0.742, widthRatio: 0.86, heightRatio: 0.10, gesture: .tapPulse),
                        SpotlightHotspot(id: "p3", badge: "3", xRatio: 0.500, yRatio: 0.861, widthRatio: 0.86, heightRatio: 0.12, gesture: .none)
                    ]
                )
            case .shrinkHabit:
                return ScreenshotSpec(
                    assetName: "HelpDemo_2_Habit",
                    fullAssetName: "HelpDemo_2_Habit_Full",
                    aspectRatio: 1206.0 / 1486.0,
                    hotspots: [
                        SpotlightHotspot(id: "h1", badge: "1", xRatio: 0.500, yRatio: 0.432, widthRatio: 0.92, heightRatio: 0.23, gesture: .none),
                        SpotlightHotspot(id: "h2", badge: "2", xRatio: 0.115, yRatio: 0.720, widthRatio: 0.12, heightRatio: 0.105, gesture: .tapPulse),
                        SpotlightHotspot(id: "h3", badge: "3", xRatio: 0.500, yRatio: 0.818, widthRatio: 0.86, heightRatio: 0.082, gesture: .tapPulse)
                    ]
                )
            case .bindAnchor:
                return ScreenshotSpec(
                    assetName: "HelpDemo_3_Anchor",
                    fullAssetName: "HelpDemo_3_Anchor_Full",
                    aspectRatio: 1206.0 / 1447.0,
                    hotspots: [
                        SpotlightHotspot(id: "a1", badge: "1", xRatio: 0.500, yRatio: 0.181, widthRatio: 0.91, heightRatio: 0.32, gesture: .none),
                        SpotlightHotspot(id: "a2", badge: "2", xRatio: 0.500, yRatio: 0.435, widthRatio: 0.92, heightRatio: 0.105, gesture: .tapPulse),
                        SpotlightHotspot(id: "a3", badge: "3", xRatio: 0.835, yRatio: 0.535, widthRatio: 0.25, heightRatio: 0.062, gesture: .tapPulse)
                    ]
                )
            case .celebrateStamp:
                return ScreenshotSpec(
                    assetName: "HelpDemo_4_Celebrate",
                    fullAssetName: "HelpDemo_4_Celebrate_Full",
                    aspectRatio: 1206.0 / 1608.0,
                    hotspots: [
                        SpotlightHotspot(id: "c1", badge: "1", xRatio: 0.500, yRatio: 0.455, widthRatio: 0.74, heightRatio: 0.22, gesture: .none),
                        SpotlightHotspot(id: "c2", badge: "2", xRatio: 0.500, yRatio: 0.810, widthRatio: 0.78, heightRatio: 0.135, gesture: .swipeRight),
                        SpotlightHotspot(id: "c3", badge: "3", xRatio: 0.500, yRatio: 0.916, widthRatio: 0.66, heightRatio: 0.075, gesture: .tapPulse)
                    ]
                )
            case .reviewInsight:
                return ScreenshotSpec(
                    assetName: "HelpDemo_5_Insight",
                    fullAssetName: "HelpDemo_5_Insight_Full",
                    aspectRatio: 1206.0 / 1844.0,
                    hotspots: [
                        SpotlightHotspot(id: "i1", badge: "1", xRatio: 0.235, yRatio: 0.135, widthRatio: 0.31, heightRatio: 0.185, gesture: .tapPulse),
                        SpotlightHotspot(id: "i2", badge: "2", xRatio: 0.835, yRatio: 0.074, widthRatio: 0.19, heightRatio: 0.065, gesture: .tapPulse),
                        SpotlightHotspot(id: "i3", badge: "3", xRatio: 0.500, yRatio: 0.590, widthRatio: 0.92, heightRatio: 0.39, gesture: .none)
                    ]
                )
            case .exportReport:
                return ScreenshotSpec(
                    assetName: "HelpDemo_6_Export",
                    fullAssetName: "HelpDemo_6_Export_Full",
                    aspectRatio: 1206.0 / 1217.0,
                    hotspots: [
                        SpotlightHotspot(id: "e1", badge: "1", xRatio: 0.600, yRatio: 0.200, widthRatio: 0.63, heightRatio: 0.26, gesture: .tapPulse),
                        SpotlightHotspot(id: "e2", badge: "2", xRatio: 0.500, yRatio: 0.621, widthRatio: 0.88, heightRatio: 0.43, gesture: .none)
                    ]
                )
            case .relaxAndCustom:
                return ScreenshotSpec(
                    assetName: "HelpDemo_7_Relax",
                    fullAssetName: "HelpDemo_7_Relax_Full",
                    aspectRatio: 1206.0 / 1806.0,
                    hotspots: [
                        SpotlightHotspot(id: "r1", badge: "1", xRatio: 0.500, yRatio: 0.135, widthRatio: 0.91, heightRatio: 0.26, gesture: .none),
                        SpotlightHotspot(id: "r2", badge: "2", xRatio: 0.500, yRatio: 0.482, widthRatio: 0.91, heightRatio: 0.40, gesture: .none),
                        SpotlightHotspot(id: "r3", badge: "3", xRatio: 0.500, yRatio: 0.825, widthRatio: 0.91, heightRatio: 0.25, gesture: .tapPulse)
                    ]
                )
            case .backupAndSync:
                return ScreenshotSpec(
                    assetName: "HelpDemo_8_Sync",
                    fullAssetName: "HelpDemo_8_Sync_Full",
                    aspectRatio: 1206.0 / 2151.0,
                    hotspots: [
                        SpotlightHotspot(id: "s1", badge: "1", xRatio: 0.500, yRatio: 0.125, widthRatio: 0.91, heightRatio: 0.22, gesture: .none),
                        SpotlightHotspot(id: "s2", badge: "2", xRatio: 0.500, yRatio: 0.422, widthRatio: 0.91, heightRatio: 0.33, gesture: .none),
                        SpotlightHotspot(id: "s3", badge: "3", xRatio: 0.500, yRatio: 0.785, widthRatio: 0.91, heightRatio: 0.36, gesture: .tapPulse)
                    ]
                )
            case .customAi:
                return ScreenshotSpec(
                    assetName: "HelpDemo_9_AI",
                    fullAssetName: "HelpDemo_9_AI_Full",
                    aspectRatio: 1206.0 / 2023.0,
                    hotspots: [
                        SpotlightHotspot(id: "ai1", badge: "1", xRatio: 0.500, yRatio: 0.415, widthRatio: 0.88, heightRatio: 0.065, gesture: .tapPulse),
                        SpotlightHotspot(id: "ai2", badge: "2", xRatio: 0.500, yRatio: 0.720, widthRatio: 0.88, heightRatio: 0.48, gesture: .none)
                    ]
                )
            }
        }

        var steps: [(badge: String, text: String)] {
            switch self {
            case .breakBigGoal:
                return [
                    ("1", "轻点左侧小绿叶方框（标准 44pt 热区），勾完一小步即可立刻进入庆祝落印。"),
                    ("2", "点开卡片输入「添加子任务」，或点击右侧「AI 拆微步骤」（Pro）把大愿望自动拆成 2 分钟微步。"),
                    ("3", "底部一排快捷按钮可标「主要矛盾」「很好处理」、设为时间锚点、编辑、置顶或归档。")
                ]
            case .shrinkHabit:
                return [
                    ("1", "顶部两枚带「基石」标签的是精选核心微习惯，轻点展开可随时查看背后的行为原理。"),
                    ("2", "轻点左侧青碧虚线圆框即可快速打卡一次（支持同一天内多次累加成长能量）。"),
                    ("3", "展开任意习惯，写一句「30 秒起步微步」或点「AI 缩小」（Pro），先把阻力降到零。")
                ]
            case .bindAnchor:
                return [
                    ("1", "点击锚点进入详情页：可设置每日触发时刻，并按需开启「附加闹钟强提醒」防止漏接。"),
                    ("2", "到点完成这一整组节拍后，直接点绿色大按钮「一键完成本节拍全部事项」批量打卡。"),
                    ("3", "点击「+ 关联管理」可随时把愿望页或习惯页里的行动挂载到当前生活锚点下。")
                ]
            case .celebrateStamp:
                return [
                    ("1", "勾选小事后会弹出手绘棉纸庆祝卡，随机送上夸夸、冷笑话或宜忌签与 2 秒微动作提示。"),
                    ("2", "按住左下角小芽顺着滑轨向右拉到底，即可完成火漆落印并点亮一颗星籽（飞入顶部成长树）。"),
                    ("3", "底部支持「换一个」随机切换语料、「存海报」留作纪念图或「分享海报」给好友。")
                ]
            case .reviewInsight:
                return [
                    ("1", "左侧「节奏分」圆环实时综合近 7 天节拍与今日动能，轻点圆环即可展开四维分数拆解。"),
                    ("2", "点击大卡片右上角「↑ 导出」即可呼出周报海报生成与 AI 复盘导出菜单。"),
                    ("3", "中间支持切换总览 / 愿望 / 习惯明细，下方「近 12 周发光热力」可轻点方格查看当日步数。")
                ]
            case .exportReport:
                return [
                    ("1", "点右上角导出弹出双项菜单：「导出给 AI 分析」（Pro）生成精简复盘提示词，「生成周报海报」免费存图。"),
                    ("2", "展开节奏分后可直观看到「7 日节拍」「今日动能」「愿望推进」「21 日惯性」四项得分与下一阶段提示。")
                ]
            case .relaxAndCustom:
                return [
                    ("1", "开启「智能放松轻提醒」后，仅在深夜/反复犹豫/连打高压达标时顶部轻拂提示，每日最多 1 次，忽略会自动降频。"),
                    ("2", "可自由拖动滑杆调配「彩虹屁」「宜忌幸运签」「冷笑话」三档庆祝文案的弹出比例。"),
                    ("3", "支持随时切换「森系花信版」「春风花瓣版」「火漆盖章版」3 套不同交互的庆祝海报样式。")
                ]
            case .backupAndSync:
                return [
                    ("1", "顶部支持将愿望、习惯、锚点与成长记录一键导出为 JSON 备份文件，或随时从 iPhone「文件」还原。"),
                    ("2", "「苹果全家桶生态」（Pro）可开启 iOS 提醒事项双向对齐与完成足迹自动写入系统日历。"),
                    ("3", "下方提供 3 档蓄力震动性格（点击可即时试震）与 3 套庆祝微音效风格包。")
                ]
            case .customAi:
                return [
                    ("1", "在「设置 → 自定义 AI 接口」上方轻点服务商标签，可自动填入 DeepSeek、免费硅基流动、智谱或阿里百炼地址。"),
                    ("2", "填入个人 API Key 后点「获取模型」一键拉取可用模型，点「保存配置 / 测试连接」即可在本地直连使用全站 AI 能力。")
                ]
            }
        }

        var jumpDestination: HelpJumpDestination {
            switch self {
            case .breakBigGoal: return .tab(.plans)
            case .shrinkHabit: return .tab(.habits)
            case .bindAnchor: return .tab(.anchors)
            case .celebrateStamp: return .growthTree
            case .reviewInsight, .exportReport: return .tab(.insights)
            case .relaxAndCustom: return .settings(.relaxCustom)
            case .backupAndSync: return .settings(.backupSync)
            case .customAi: return .settings(.customAi)
            }
        }

        var jumpTitle: String {
            switch self {
            case .breakBigGoal: return "前往「愿望」页试试"
            case .shrinkHabit: return "前往「习惯」页打卡"
            case .bindAnchor: return "前往「锚点」页看看"
            case .celebrateStamp: return "打开「成长树」看足迹"
            case .reviewInsight: return "前往「洞察」页看热力"
            case .exportReport: return "前往「洞察」页导出"
            case .relaxAndCustom: return "前往设置 · 放松与庆祝"
            case .backupAndSync: return "前往设置 · 备份与同步"
            case .customAi: return "前往设置 · 自定义 AI"
            }
        }

        var jumpIcon: String {
            switch self {
            case .breakBigGoal: return "checkmark.square.fill"
            case .shrinkHabit: return "leaf.fill"
            case .bindAnchor: return "calendar.badge.clock"
            case .celebrateStamp: return "leaf.circle.fill"
            case .reviewInsight: return "chart.bar.fill"
            case .exportReport: return "square.and.arrow.up"
            case .relaxAndCustom: return "slider.horizontal.3"
            case .backupAndSync: return "folder.badge.gearshape"
            case .customAi: return "key.fill"
            }
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var activeMission: TaskMission = .breakBigGoal
    @State private var showFoggPrincipleSheet: Bool = false
    @State private var zoomedAssetName: String? = nil

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 顶部 9 大目标胶囊导航
                missionChipBar
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 8)

                // 中间横向真机聚光灯图解画册
                TabView(selection: $activeMission) {
                    ForEach(TaskMission.allCases) { mission in
                        ScrollView(showsIndicators: false) {
                            missionCard(mission)
                                .padding(.horizontal, 18)
                                .padding(.top, 4)
                                .padding(.bottom, 16)
                        }
                        .tag(mission)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                // 底部画册进度条 + 上一页 / 下一页
                bottomNavigatorBar
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 12)
                    .background(BotanicalTheme.backgroundTop.opacity(0.96))
            }
            .background(BotanicalTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("实战图解指南")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        showFoggPrincipleSheet = true
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "lightbulb.fill")
                                .font(.system(size: 11.5, weight: .bold))
                            Text("原理")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .foregroundColor(BotanicalTheme.primaryDark)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        SensoryFeedbackService.shared.lightTap()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundColor(BotanicalTheme.primary)
                }
            }
            .sheet(isPresented: $showFoggPrincipleSheet) {
                foggPrincipleModal
                    .presentationDetents([.medium])
            }
            .fullScreenCover(isPresented: Binding(
                get: { zoomedAssetName != nil },
                set: { if !$0 { zoomedAssetName = nil } }
            )) {
                if let asset = zoomedAssetName {
                    zoomedScreenshotViewer(assetName: asset)
                }
            }
        }
    }

    // MARK: - 顶部目标导航栏

    private var missionChipBar: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(TaskMission.allCases) { mission in
                        let selected = activeMission == mission
                        Button {
                            SensoryFeedbackService.shared.selection()
                            withAnimation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.fluidSwitch) {
                                activeMission = mission
                            }
                        } label: {
                            Text(mission.shortChip)
                                .font(.system(size: 12.5, weight: selected ? .bold : .semibold, design: .rounded))
                                .foregroundColor(selected ? .white : BotanicalTheme.textSecondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(selected ? BotanicalTheme.primary : BotanicalTheme.surface)
                                .clipShape(Capsule())
                                .overlay(
                                    Capsule().stroke(selected ? Color.clear : BotanicalTheme.border, lineWidth: 0.9)
                                )
                        }
                        .buttonStyle(.plain)
                        .id(mission.id)
                    }
                }
            }
            .onChange(of: activeMission) { newMission in
                withAnimation(reduceMotion ? BotanicalMotion.gentleFade : .easeInOut(duration: 0.24)) {
                    proxy.scrollTo(newMission.id, anchor: .center)
                }
            }
        }
    }

    // MARK: - 底部翻页栏

    private var bottomNavigatorBar: some View {
        HStack(spacing: 12) {
            Button {
                SensoryFeedbackService.shared.selection()
                let prevRaw = max(1, activeMission.rawValue - 1)
                if let prev = TaskMission(rawValue: prevRaw) {
                    withAnimation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.fluidSwitch) {
                        activeMission = prev
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11.5, weight: .bold))
                    Text("上一页")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundColor(activeMission.rawValue == 1 ? BotanicalTheme.textHint : BotanicalTheme.primaryDark)
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(BotanicalTheme.surface)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(BotanicalTheme.border, lineWidth: 0.9))
            }
            .disabled(activeMission.rawValue == 1)

            Spacer()

            // 页码圆点指示
            HStack(spacing: 5) {
                ForEach(TaskMission.allCases) { m in
                    Capsule()
                        .fill(m == activeMission ? BotanicalTheme.primary : BotanicalTheme.primary.opacity(0.22))
                        .frame(width: m == activeMission ? 16 : 5.5, height: 5.5)
                        .animation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.fluidSwitch, value: activeMission)
                }
            }

            Spacer()

            Button {
                SensoryFeedbackService.shared.selection()
                if activeMission.rawValue == TaskMission.allCases.count {
                    dismiss()
                } else if let next = TaskMission(rawValue: activeMission.rawValue + 1) {
                    withAnimation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.fluidSwitch) {
                        activeMission = next
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(activeMission.rawValue == TaskMission.allCases.count ? "开始使用" : "下一页")
                        .font(.system(size: 13, weight: .bold))
                    Image(systemName: activeMission.rawValue == TaskMission.allCases.count ? "checkmark" : "chevron.right")
                        .font(.system(size: 11.5, weight: .bold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(BotanicalTheme.primaryGradient)
                .clipShape(Capsule())
                .shadow(color: BotanicalTheme.primary.opacity(0.20), radius: 8, y: 3)
            }
        }
    }

    // MARK: - 单个目标任务卡片

    private func missionCard(_ mission: TaskMission) -> some View {
        let spec = mission.screenshotSpec
        let hasRealScreenshot = UIImage(named: spec.assetName) != nil

        return VStack(alignment: .leading, spacing: 14) {
            // 1. 场景胶囊 + 主标题
            VStack(alignment: .leading, spacing: 5) {
                Text(mission.goalTag)
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3.5)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())

                Text(mission.title)
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // 2. 真实截图 + 等比聚光灯标注舞台
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(BotanicalTheme.primary)
                            .frame(width: 6, height: 6)
                        Text("真机界面图解")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }
                    Spacer()
                    Label("轻点图片看全屏原图", systemImage: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primary)
                }

                if hasRealScreenshot {
                    realScreenshotSpotlightStage(spec: spec)
                } else {
                    missingAssetFallbackCard(mission)
                }
            }
            .padding(12)
            .background(BotanicalTheme.surfaceMuted)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(BotanicalTheme.border, lineWidth: 0.9)
            )

            // 3. 对应图片标注 ①②③ 的步骤说明
            VStack(alignment: .leading, spacing: 9) {
                ForEach(mission.steps, id: \.badge) { step in
                    HStack(alignment: .top, spacing: 9) {
                        stepNumberBadge(step.badge)
                        Text(step.text)
                            .font(.system(size: 13))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .lineSpacing(3.5)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            // 4. 一键直达对应功能页
            Button {
                SensoryFeedbackService.shared.selection()
                if let onJump {
                    onJump(mission.jumpDestination)
                } else {
                    dismiss()
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: mission.jumpIcon)
                        .font(.system(size: 12.5, weight: .bold))
                    Text(mission.jumpTitle)
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    Spacer(minLength: 4)
                    Image(systemName: "arrow.right")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(BotanicalTheme.primarySoft)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(BotanicalTheme.primary.opacity(0.22), lineWidth: 0.85)
                )
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
        }
        .padding(16)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(BotanicalTheme.border, lineWidth: 0.9)
        )
        .shadow(color: BotanicalTheme.shadowLight, radius: 8, y: 3)
    }

    // MARK: - 等比真机截图聚光灯高亮引擎

    private func realScreenshotSpotlightStage(spec: ScreenshotSpec) -> some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            zoomedAssetName = UIImage(named: spec.fullAssetName) != nil ? spec.fullAssetName : spec.assetName
        } label: {
            Image(spec.assetName)
                .resizable()
                .interpolation(.high)
                .aspectRatio(spec.aspectRatio, contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: 410)
                .overlay {
                    GeometryReader { geo in
                        ZStack {
                            // 温和半透明暗角 + 镂空聚光灯高亮热区
                            Canvas { context, size in
                                context.fill(
                                    Path(CGRect(origin: .zero, size: size)),
                                    with: .color(Color.black.opacity(0.22))
                                )
                                context.blendMode = .destinationOut
                                for spot in spec.hotspots {
                                    let w = size.width * spot.widthRatio
                                    let h = size.height * spot.heightRatio
                                    let rect = CGRect(
                                        x: size.width * spot.xRatio - w / 2,
                                        y: size.height * spot.yRatio - h / 2,
                                        width: w,
                                        height: h
                                    )
                                    let path = Path(roundedRect: rect, cornerRadius: 12)
                                    context.fill(path, with: .color(.white))
                                }
                            }
                            .compositingGroup()

                            // 热区暖金描边 + ①②③ 数字角标 + 手势引导
                            ForEach(spec.hotspots) { spot in
                                let w = geo.size.width * spot.widthRatio
                                let h = geo.size.height * spot.heightRatio
                                let cx = geo.size.width * spot.xRatio
                                let cy = geo.size.height * spot.yRatio

                                ZStack(alignment: .topLeading) {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(Color(hex: 0xF5B942), lineWidth: 2)
                                        .frame(width: w, height: h)
                                        .shadow(color: Color(hex: 0xF5B942).opacity(0.45), radius: 5)

                                    stepNumberBadge(spot.badge, highlight: true)
                                        .offset(x: -7, y: -7)

                                    if spot.gesture != .none {
                                        FloatingGestureHintView(kind: spot.gesture)
                                            .frame(width: w, height: h)
                                    }
                                }
                                .position(x: cx, y: cy)
                            }
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(BotanicalTheme.border.opacity(0.9), lineWidth: 1)
                )
                .shadow(color: BotanicalTheme.shadowLight, radius: 8, y: 3)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
    }

    private func missingAssetFallbackCard(_ mission: TaskMission) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "photo.on.rectangle")
                .font(.system(size: 26, weight: .semibold))
                .foregroundColor(BotanicalTheme.primary)
            Text(mission.shortChip)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)
            Text("真机截图加载中")
                .font(.system(size: 12))
                .foregroundColor(BotanicalTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func zoomedScreenshotViewer(assetName: String) -> some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            Image(assetName)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(16)

            Button {
                SensoryFeedbackService.shared.lightTap()
                zoomedAssetName = nil
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 30))
                    .foregroundColor(.white.opacity(0.88))
                    .padding(20)
            }
            .accessibilityLabel("关闭全屏截图")
        }
    }

    private func stepNumberBadge(_ num: String, highlight: Bool = false) -> some View {
        Text(num)
            .font(.system(size: 11, weight: .heavy, design: .rounded))
            .foregroundColor(.white)
            .frame(width: 20, height: 20)
            .background(highlight ? Color(hex: 0xE07A2F) : BotanicalTheme.primary)
            .clipShape(Circle())
            .shadow(color: (highlight ? Color(hex: 0xE07A2F) : BotanicalTheme.primary).opacity(0.32), radius: 3, y: 1)
    }

    // MARK: - 福格行为模型原理弹窗

    private var foggPrincipleModal: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("B = MAP")
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundColor(BotanicalTheme.primary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3.5)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())

                principleRow(step: "1. 变小（降低能力阻力）", desc: "不想动不是因为懒，而是目标太大。拆成 2 分钟微步骤或 30 秒起步动作，阻力瞬间消失。")
                principleRow(step: "2. 绑定（固定生活提示）", desc: "把新习惯挂在「起床」「午饭后」「睡前」等固定生活锚点上，靠节奏自然触发。")
                principleRow(step: "3. 庆祝（即时正向回馈）", desc: "做完立刻盖章庆祝 1 秒，让大脑记住赢的感觉；状态不好时允许自己先放松。")
                Spacer()
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BotanicalTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("福格微习惯原理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("知道了") { showFoggPrincipleSheet = false }
                        .foregroundColor(BotanicalTheme.primary)
                }
            }
        }
    }

    private func principleRow(step: String, desc: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(step)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
            Text(desc)
                .font(.system(size: 12.5))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3.5)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// 悬浮手势动效提示组件（在真机截图热区上指示点击或向右滑动，兼容系统减少动态效果）
private struct FloatingGestureHintView: View {
    let kind: HelpSheet.GestureOverlayKind
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animate: Bool = false

    var body: some View {
        Group {
            switch kind {
            case .none:
                EmptyView()
            case .tapPulse:
                Circle()
                    .stroke(Color.white.opacity(0.92), lineWidth: 2)
                    .frame(width: 24, height: 24)
                    .scaleEffect(reduceMotion ? 1.0 : (animate ? 1.45 : 0.85))
                    .opacity(reduceMotion ? 0.85 : (animate ? 0.0 : 0.9))
            case .swipeRight:
                Image(systemName: "hand.point.up.left.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.45), radius: 3)
                    .offset(x: reduceMotion ? 0 : (animate ? 24 : -20), y: 4)
            }
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.25).repeatForever(autoreverses: kind != .tapPulse)) {
                animate = true
            }
        }
    }
}
