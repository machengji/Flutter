import SwiftUI

/// 目标任务驱动的「实景交互图例」使用帮助（6 大高频真实场景 + 1:1 高保真可试玩微缩界面图例 + ①②③ 编号标注）
struct HelpSheet: View {
    @Environment(\.dismiss) private var dismiss

    enum TaskMission: Int, CaseIterable, Identifiable {
        case breakBigGoal = 1
        case shrinkHabit = 2
        case bindAnchor = 3
        case celebrateStamp = 4
        case reviewAndExport = 5
        case tipsAndSync = 6

        var id: Int { rawValue }

        var shortChip: String {
            switch self {
            case .breakBigGoal: return "1. 拆小目标"
            case .shrinkHabit: return "2. 养成习惯"
            case .bindAnchor: return "3. 防忘提醒"
            case .celebrateStamp: return "4. 盖章庆祝"
            case .reviewAndExport: return "5. 复盘导出"
            case .tipsAndSync: return "6. 换景同步"
            }
        }

        var goalTag: String {
            switch self {
            case .breakBigGoal: return "目标 1 · 大目标不想动？"
            case .shrinkHabit: return "目标 2 · 习惯难坚持？"
            case .bindAnchor: return "目标 3 · 总是忘记做？"
            case .celebrateStamp: return "目标 4 · 做完没感觉？"
            case .reviewAndExport: return "目标 5 · 想复盘发给 AI？"
            case .tipsAndSync: return "目标 6 · 换景与同步技巧"
            }
        }

        var title: String {
            switch self {
            case .breakBigGoal: return "把卡住的大目标，拆成 2 分钟微步骤"
            case .shrinkHabit: return "把难坚持的习惯，缩成 30 秒起步动作"
            case .bindAnchor: return "把要做的事，挂到每天必做的生活节点"
            case .celebrateStamp: return "1 秒盖章发光，让大脑记住赢的感觉"
            case .reviewAndExport: return "看懂节奏分，一键导出给 AI 或存周报"
            case .tipsAndSync: return "轻点换水彩风景、同步苹果日历与放心休息"
            }
        }

        var interactiveHint: String {
            switch self {
            case .breakBigGoal: return "图例可点：试试点左侧圆框打勾"
            case .shrinkHabit: return "图例可点：试试点青碧方框打卡"
            case .bindAnchor: return "图例可点：试试点「一键全部完成」"
            case .celebrateStamp: return "图例可点：试试点滑轨体验落印"
            case .reviewAndExport: return "图例可点：试试点右上角「导出」"
            case .tipsAndSync: return "图例可点：试试轻点上方水彩风景"
            }
        }

        var steps: [(badge: String, text: String)] {
            switch self {
            case .breakBigGoal:
                return [
                    ("1", "在「愿望」页轻点卡片展开，写下 2 分钟能动手的下一步，或点「AI拆微步骤」（Pro）一键拆分。"),
                    ("2", "向右滑卡片可标为「主要矛盾」置顶聚焦；长按可标「很好处理」方便碎片时间清掉。"),
                    ("3", "做完一小步，点左侧绿色圆框打勾，立刻收获庆祝。")
                ]
            case .shrinkHabit:
                return [
                    ("1", "在「习惯」页展开卡片，把大习惯缩成 30 秒起步微步（如「跑步」→「换上跑鞋」），或点「AI 缩小」（Pro）。"),
                    ("2", "只要做到起步微步就算赢，轻点左侧青碧方框完成打卡（一天内可多次累加）。"),
                    ("3", "带「基石」标签的是精选核心微习惯，展开可看背后的行为原理。")
                ]
            case .bindAnchor:
                return [
                    ("1", "在「锚点」页点右下角「+」，把「起床喝水后」「午饭后」「睡前」等固定时刻建成锚点。"),
                    ("2", "点开锚点卡片，打开定时提醒并把相关的愿望和微习惯挂上去。"),
                    ("3", "到点做完这一组后，点「一键全部完成」一次打卡；左滑锚点可删除（不删关联愿望）。")
                ]
            case .celebrateStamp:
                return [
                    ("1", "每勾完一件小事就会弹出庆祝页：火漆盖章版按住小芽右滑到底自动落印（春风/花信版长按印章）。"),
                    ("2", "每次落印都会点亮一颗星籽并随机送上彩虹屁、诗词或冷笑话，强化正向成就感。"),
                    ("3", "随时点顶栏右上角「今日 +N」胶囊，打开全屏「成长树」回看累计足迹。")
                ]
            case .reviewAndExport:
                return [
                    ("1", "切到底部「洞察」页，轻点左侧「节奏分」圆环可展开分数拆解，点热力图方格看当日步数。"),
                    ("2", "点大卡右上角「↑ 导出」：选「生成周报海报」（免费）直接存图，或选「导出给 AI 分析」（Pro）。"),
                    ("3", "在「愿望 / 习惯」分段点任意一条排名，会直接跳回主列表并精准展开对应卡片。")
                ]
            case .tipsAndSync:
                return [
                    ("1", "愿望 / 习惯 / 锚点页顶部共有 18 幅早午晚日系水彩横幅，轻点画面即可随时切换风景。"),
                    ("2", "点左上角「=」进「设置与同步」：可开 iOS 提醒/日历双向同步（Pro）、配自定义 AI 接口（Pro）或导出 JSON 备份。"),
                    ("3", "累了、卡壳或深夜打开时，微步会温柔提醒你先放松——不一定要完成任务，照顾好状态最重要。")
                ]
            }
        }
    }

    @State private var activeMission: TaskMission = .breakBigGoal
    @State private var showFoggModel: Bool = false

    // 6 个真实图例的轻量互动试玩状态
    @State private var demoPlanDone: Bool = false
    @State private var demoHabitCount: Int = 3
    @State private var demoAnchorAllDone: Bool = false
    @State private var demoStamped: Bool = false
    @State private var demoExportMenuOpen: Bool = true
    @State private var demoBannerVariant2: Bool = false

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                VStack(spacing: 0) {
                    // 顶部 6 大目标快捷跳转条
                    missionChipBar(proxy: proxy)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(BotanicalTheme.backgroundTop.opacity(0.96))

                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 18) {
                            introBanner

                            ForEach(TaskMission.allCases) { mission in
                                missionCard(mission)
                                    .id(mission.id)
                            }

                            foggModelAccordion
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 6)
                        .padding(.bottom, 30)
                    }
                }
            }
            .background(BotanicalTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("实战图解指南")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        SensoryFeedbackService.shared.lightTap()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundColor(BotanicalTheme.primary)
                }
            }
        }
    }

    // MARK: - 顶部目标导航栏

    private func missionChipBar(proxy: ScrollViewProxy) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(TaskMission.allCases) { mission in
                    let selected = activeMission == mission
                    Button {
                        SensoryFeedbackService.shared.selection()
                        activeMission = mission
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                            proxy.scrollTo(mission.id, anchor: .top)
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
                }
            }
        }
    }

    private var introBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "hand.point.up.left.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(BotanicalTheme.primary)
                .frame(width: 38, height: 38)
                .background(BotanicalTheme.primarySoft)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text("跟着 6 个真实场景，1 分钟上手微步")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Text("每张图例都还原了真实界面，还可以直接点击试玩手感。")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(BotanicalTheme.primarySoft.opacity(0.45))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(BotanicalTheme.primary.opacity(0.22), lineWidth: 1)
        )
    }

    // MARK: - 单个目标任务大卡（标题 + 真实交互图例 + 3 步大白话）

    private func missionCard(_ mission: TaskMission) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            // 1. 目标痛点标签 + 主标题
            VStack(alignment: .leading, spacing: 4) {
                Text(mission.goalTag)
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())

                Text(mission.title)
                    .font(.system(size: 16.5, weight: .heavy, design: .rounded))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // 2. 1:1 高保真微缩界面图例舞台（带「可试玩」提示）
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(BotanicalTheme.primary)
                            .frame(width: 6, height: 6)
                        Text("界面实景图例")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }
                    Spacer()
                    Text(mission.interactiveHint)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primary)
                }

                mockupView(for: mission)
            }
            .padding(12)
            .background(Color(hex: 0xF3F7F3))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(BotanicalTheme.primary.opacity(0.16), lineWidth: 1)
            )

            // 3. 3 步极简大白话（对应图例上的 ① ② ③）
            VStack(alignment: .leading, spacing: 8) {
                ForEach(mission.steps, id: \.badge) { step in
                    HStack(alignment: .top, spacing: 8) {
                        stepNumberBadge(step.badge)
                        Text(step.text)
                            .font(.system(size: 12.5))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(16)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(BotanicalTheme.border, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.03), radius: 8, y: 3)
    }

    private func stepNumberBadge(_ num: String, highlight: Bool = false) -> some View {
        Text(num)
            .font(.system(size: 10.5, weight: .heavy, design: .rounded))
            .foregroundColor(.white)
            .frame(width: 19, height: 19)
            .background(highlight ? Color(hex: 0xE07A2F) : BotanicalTheme.primary)
            .clipShape(Circle())
            .shadow(color: (highlight ? Color(hex: 0xE07A2F) : BotanicalTheme.primary).opacity(0.32), radius: 3, y: 1)
    }

    // MARK: - 6 幅 1:1 高保真可试玩微缩界面图例

    @ViewBuilder
    private func mockupView(for mission: TaskMission) -> some View {
        switch mission {
        case .breakBigGoal:
            planCardMockup
        case .shrinkHabit:
            habitCardMockup
        case .bindAnchor:
            anchorCardMockup
        case .celebrateStamp:
            celebrationStampMockup
        case .reviewAndExport:
            insightExportMockup
        case .tipsAndSync:
            bannerAndSyncMockup
        }
    }

    /// 图例 1：愿望卡片（拆小目标 + 主要矛盾 + 打勾完成）
    private var planCardMockup: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                // ③ 左侧绿色圆框（可点打勾）
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                        demoPlanDone.toggle()
                    }
                } label: {
                    ZStack(alignment: .topLeading) {
                        Circle()
                            .fill(demoPlanDone ? BotanicalTheme.primary : Color.white)
                            .frame(width: 28, height: 28)
                            .overlay(
                                Circle().stroke(BotanicalTheme.primary, lineWidth: 2)
                            )
                            .overlay {
                                if demoPlanDone {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .heavy))
                                        .foregroundColor(.white)
                                }
                            }
                        stepNumberBadge("3", highlight: true)
                            .offset(x: -7, y: -7)
                    }
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(demoPlanDone ? "已迈出一小步！" : "写完季度总结报告")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(demoPlanDone ? BotanicalTheme.primary : Color(hex: 0x1B3F2E))
                            .strikethrough(demoPlanDone)

                        // ② 主要矛盾火焰标
                        HStack(spacing: 2) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 9))
                            Text("主要矛盾")
                                .font(.system(size: 9.5, weight: .bold))
                        }
                        .foregroundColor(Color(hex: 0xC85A17))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color(hex: 0xFCEAD7))
                        .clipShape(Capsule())
                        .overlay(alignment: .topTrailing) {
                            stepNumberBadge("2", highlight: true)
                                .offset(x: 9, y: -9)
                        }
                    }

                    Text("已拆 1 个微步骤 · 先做最容易的一步")
                        .font(.system(size: 11))
                        .foregroundColor(BotanicalTheme.textHint)
                }
                Spacer(minLength: 0)
            }

            // 展开区：2 分钟微步骤输入 + AI 拆微步骤
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    Text("打开文档写 3 个小标题")
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 15))
                        .foregroundColor(BotanicalTheme.primary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color(hex: 0xF5F8F5))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                HStack(spacing: 3) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 10, weight: .bold))
                    Text("AI拆微步骤")
                        .font(.system(size: 10.5, weight: .bold))
                        .lineLimit(1)
                }
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 9)
                .padding(.vertical, 7)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())
                .fixedSize(horizontal: true, vertical: false)
                .overlay(alignment: .topTrailing) {
                    stepNumberBadge("1", highlight: true)
                        .offset(x: 6, y: -9)
                }
            }
        }
        .padding(13)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color(hex: 0xDDE8DF), lineWidth: 1)
        )
    }

    /// 图例 2：微习惯卡片（青碧打卡框 + 30 秒起步微步 + AI 缩小）
    private var habitCardMockup: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 11) {
                // ② 50×50 青碧打卡框（可点累加）
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.72)) {
                        demoHabitCount += 1
                    }
                } label: {
                    ZStack(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color(hex: 0x2F7A67))
                            .frame(width: 46, height: 46)
                            .overlay {
                                VStack(spacing: 1) {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 14, weight: .heavy))
                                    Text("\(demoHabitCount)次")
                                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                }
                                .foregroundColor(.white)
                            }
                        stepNumberBadge("2", highlight: true)
                            .offset(x: -7, y: -7)
                    }
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Text("每天户外散步")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(Color(hex: 0x1A3D34))
                        Text("基石")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(Color(hex: 0x9A6108))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color(hex: 0xFEF3C7))
                            .clipShape(Capsule())
                    }
                    HStack(spacing: 4) {
                        Image(systemName: "leaf.fill")
                            .font(.system(size: 9.5))
                        Text("起步微步：换上运动鞋站到门口")
                            .font(.system(size: 11.5, weight: .semibold))
                            .lineLimit(1)
                    }
                    .foregroundColor(Color(hex: 0x246A59))
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                Text("太难坚持？点右侧让 AI 帮你缩成 30 秒动作")
                    .font(.system(size: 11))
                    .foregroundColor(BotanicalTheme.textHint)
                    .lineLimit(1)
                Spacer(minLength: 0)
                HStack(spacing: 3) {
                    Image(systemName: "arrow.down.right.and.arrow.up.left")
                        .font(.system(size: 9.5, weight: .bold))
                    Text("AI 缩小")
                        .font(.system(size: 10.5, weight: .bold))
                }
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())
                .fixedSize(horizontal: true, vertical: false)
                .overlay(alignment: .topTrailing) {
                    stepNumberBadge("1", highlight: true)
                        .offset(x: 6, y: -9)
                }
            }
        }
        .padding(13)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color(hex: 0xD2E8E1), lineWidth: 1)
        )
    }

    /// 图例 3：生活时间锚点卡片（定时提醒 + 绑定微行动 + 一键全部完成）
    private var anchorCardMockup: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "clock.fill")
                        .font(.system(size: 12))
                        .foregroundColor(Color(hex: 0xB86A22))
                    Text("07:30 · 起床喝温水后")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(Color(hex: 0x3D2B1A))
                }
                .overlay(alignment: .topLeading) {
                    stepNumberBadge("1", highlight: true)
                        .offset(x: -9, y: -11)
                }
                Spacer()
                Text("提醒已开")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
            }

            VStack(alignment: .leading, spacing: 5) {
                anchorMiniItem(title: "拉伸肩颈 30 秒（微习惯）", done: demoAnchorAllDone)
                anchorMiniItem(title: "看一眼今日主要矛盾（愿望）", done: demoAnchorAllDone)
            }

            Button {
                SensoryFeedbackService.shared.lightTap()
                withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                    demoAnchorAllDone.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: demoAnchorAllDone ? "checkmark.seal.fill" : "checkmark.circle.fill")
                        .font(.system(size: 12.5, weight: .bold))
                    Text(demoAnchorAllDone ? "本组已全部完成（点此重置）" : "一键全部完成")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 34)
                .background {
                    if demoAnchorAllDone {
                        BotanicalTheme.primaryDark
                    } else {
                        BotanicalTheme.primaryGradient
                    }
                }
                .clipShape(Capsule())
                .overlay(alignment: .topTrailing) {
                    stepNumberBadge("2", highlight: true)
                        .offset(x: 4, y: -8)
                }
            }
            .buttonStyle(.plain)
        }
        .padding(13)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color(hex: 0xEFE0CC), lineWidth: 1)
        )
    }

    private func anchorMiniItem(title: String, done: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 13))
                .foregroundColor(done ? BotanicalTheme.primary : BotanicalTheme.textHint)
            Text(title)
                .font(.system(size: 12))
                .foregroundColor(done ? BotanicalTheme.textHint : BotanicalTheme.textPrimary)
                .strikethrough(done)
        }
    }

    /// 图例 4：1 秒盖章庆祝滑轨 + 右上角今日成长树胶囊
    private var celebrationStampMockup: some View {
        VStack(spacing: 10) {
            // 顶部模拟栏：右上角 ② 今日 +7
            HStack {
                Text("完成任意小事自动弹出")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(BotanicalTheme.textHint)
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 10.5))
                    Text(demoStamped ? "今日 +8" : "今日 +7")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                }
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color(hex: 0xE2F2E7))
                .clipShape(Capsule())
                .overlay(alignment: .topTrailing) {
                    stepNumberBadge("2", highlight: true)
                        .offset(x: 7, y: -9)
                }
            }

            // 宣纸底火漆盖章滑轨（可点切换落印状态）
            Button {
                SensoryFeedbackService.shared.lightTap()
                withAnimation(.spring(response: 0.34, dampingFraction: 0.76)) {
                    demoStamped.toggle()
                }
            } label: {
                VStack(spacing: 8) {
                    Text(demoStamped ? "✨ 已落印发光！星籽 +1" : "深吸一口气，在心里放一朵小烟花")
                        .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                        .foregroundColor(demoStamped ? Color(hex: 0x9A6108) : Color(hex: 0x164E35))

                    ZStack(alignment: demoStamped ? .trailing : .leading) {
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: 0xEFE2CC), Color(hex: 0xF8EEDB)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(height: 44)
                            .overlay(
                                Capsule().stroke(Color(hex: 0xD99429).opacity(0.55), lineWidth: 1.1)
                            )

                        HStack {
                            Spacer()
                            Text(demoStamped ? "点此重玩盖章" : "向右滑小芽落印 →")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(Color(hex: 0x8A6332))
                            Spacer()
                        }

                        Image("StampMascotF1")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 36, height: 36)
                            .padding(.horizontal, 5)
                    }
                    .overlay(alignment: .topLeading) {
                        stepNumberBadge("1", highlight: true)
                            .offset(x: -5, y: -9)
                    }
                }
                .padding(12)
                .background(Color(hex: 0xFBF6EC))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color(hex: 0xE7D5B8), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(13)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color(hex: 0xE2E8E2), lineWidth: 1)
        )
    }

    /// 图例 5：洞察页双环节奏分 + 右上角导出下拉菜单 + 迷你热力图
    private var insightExportMockup: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                // ① 双环节奏分圆环
                ZStack {
                    Circle()
                        .stroke(Color(hex: 0xE3ECE6), lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: 0.77)
                        .stroke(BotanicalTheme.primary, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Circle()
                        .trim(from: 0, to: 0.62)
                        .stroke(Color(hex: 0xE09F3E), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(8)
                    VStack(spacing: 0) {
                        Text("77")
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundColor(Color(hex: 0x1B3F2E))
                        Text("节奏分")
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textHint)
                    }
                }
                .frame(width: 62, height: 62)
                .overlay(alignment: .topLeading) {
                    stepNumberBadge("1", highlight: true)
                        .offset(x: -7, y: -7)
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("火力全开期")
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundColor(Color(hex: 0x1B3F2E))
                        Spacer()
                        // ② 右上角「↑ 导出」胶囊（可点展开/收起下拉菜单）
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                                demoExportMenuOpen.toggle()
                            }
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.system(size: 10, weight: .bold))
                                Text("导出")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4.5)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                            .overlay(alignment: .topTrailing) {
                                stepNumberBadge("2", highlight: true)
                                    .offset(x: 7, y: -9)
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    if demoExportMenuOpen {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 5) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(BotanicalTheme.primary)
                                Text("导出给 AI 分析")
                                    .font(.system(size: 11, weight: .bold))
                                Text("Pro")
                                    .font(.system(size: 9, weight: .heavy))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(BotanicalTheme.accentWarm)
                                    .clipShape(Capsule())
                            }
                            Divider()
                            HStack(spacing: 5) {
                                Image(systemName: "photo.on.rectangle.angled")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                                Text("生成周报海报（免费）")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                            }
                        }
                        .padding(8)
                        .background(Color(hex: 0xF7FAF8))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(BotanicalTheme.primary.opacity(0.22), lineWidth: 0.9)
                        )
                        .transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .topTrailing)))
                    }
                }
            }

            // ③ 迷你热力图预览
            HStack(spacing: 4) {
                Text("近 12 周热力")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                Spacer()
                let shades: [Double] = [0.12, 0.28, 0.55, 0.85, 0.40, 0.95, 0.70]
                HStack(spacing: 3) {
                    ForEach(Array(shades.enumerated()), id: \.offset) { _, op in
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(BotanicalTheme.primary.opacity(op))
                            .frame(width: 13, height: 13)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    stepNumberBadge("3", highlight: true)
                        .offset(x: 8, y: -10)
                }
            }
            .padding(.top, 2)
        }
        .padding(13)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color(hex: 0xDCE7DF), lineWidth: 1)
        )
    }

    /// 图例 6：真实水彩横幅轻点换景 + 苹果提醒/日历同步预览
    private var bannerAndSyncMockup: some View {
        VStack(spacing: 10) {
            // ① 真实水彩风景横幅（轻点切换变体 1 / 变体 2）
            Button {
                SensoryFeedbackService.shared.lightTap()
                withAnimation(.easeInOut(duration: 0.35)) {
                    demoBannerVariant2.toggle()
                }
            } label: {
                ZStack(alignment: .bottomLeading) {
                    Image(demoBannerVariant2 ? "IllustHeaderHeroMorning2" : "IllustHeaderHeroMorning")
                        .resizable()
                        .scaledToFill()
                        .frame(height: 82)
                        .frame(maxWidth: .infinity)
                        .clipped()

                    LinearGradient(
                        colors: [Color.black.opacity(0.42), Color.clear],
                        startPoint: .bottom,
                        endPoint: .top
                    )

                    HStack {
                        Text(demoBannerVariant2 ? "已切换风景 2 · 再点切回" : "轻点这里切换当日另一幅水彩")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                        Spacer()
                        Image(systemName: "hand.tap.fill")
                            .font(.system(size: 12))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 7)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(alignment: .topLeading) {
                    stepNumberBadge("1", highlight: true)
                        .offset(x: -5, y: -7)
                }
            }
            .buttonStyle(.plain)

            // ② 苹果提醒/日历同步 + ③ 放松守护
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: "calendar.badge.clock")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.primary)
                    Text("提醒 & 日历同步")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(1)
                    Text("Pro")
                        .font(.system(size: 9, weight: .heavy))
                        .foregroundColor(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(BotanicalTheme.accentWarm)
                        .clipShape(Capsule())
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity)
                .background(Color(hex: 0xF4F9F5))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(alignment: .topLeading) {
                    stepNumberBadge("2", highlight: true)
                        .offset(x: -5, y: -8)
                }

                HStack(spacing: 4) {
                    Image(systemName: "cup.and.saucer.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(Color(hex: 0x3A6B52))
                    Text("累了先放松")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(Color(hex: 0x2D5742))
                        .lineLimit(1)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 7)
                .background(Color(hex: 0xE7F4EC))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    stepNumberBadge("3", highlight: true)
                        .offset(x: 5, y: -8)
                }
            }
        }
        .padding(13)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color(hex: 0xDDE8DF), lineWidth: 1)
        )
    }

    // MARK: - 底部可折叠：福格行为模型速读

    private var foggModelAccordion: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                SensoryFeedbackService.shared.lightTap()
                withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                    showFoggModel.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Text("B = MAP")
                        .font(.system(size: 10.5, weight: .heavy))
                        .foregroundColor(BotanicalTheme.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                    Text("为什么这样设计？福格微习惯原理")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.textHint)
                        .rotationEffect(.degrees(showFoggModel ? 180 : 0))
                }
            }
            .buttonStyle(.plain)

            if showFoggModel {
                VStack(alignment: .leading, spacing: 8) {
                    principleRow(step: "1. 变小（降低能力阻力）", desc: "不想动不是因为懒，而是目标太大。拆成 2 分钟微步骤或 30 秒起步动作，阻力瞬间消失。")
                    principleRow(step: "2. 绑定（固定生活提示）", desc: "把新习惯挂在「起床」「午饭后」「睡前」等固定生活锚点上，靠节奏自然触发。")
                    principleRow(step: "3. 庆祝（即时正向回馈）", desc: "做完立刻盖章庆祝 1 秒，让大脑记住赢的感觉；状态不好时允许自己先放松。")
                }
                .padding(.top, 2)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(15)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(BotanicalTheme.border, lineWidth: 1)
        )
    }

    private func principleRow(step: String, desc: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(step)
                .font(.system(size: 12.5, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
            Text(desc)
                .font(.system(size: 12))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3)
        }
    }
}
