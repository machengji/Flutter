import SwiftUI

enum HelpJumpDestination: Equatable {
    case tab(MainTabView.ActiveTab)
    case growthTree
    case settings(SettingsSheet.SectionAnchor)
}

/// 1B+ 9 页纯代码活态微缩交互使用帮助（彻底移除旧 HelpDemo_1~9 截图与「星籽/赢的感觉」话术）
struct HelpSheet: View {
    var onJump: ((HelpJumpDestination) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    private struct MissionSpec: Identifiable {
        let id: Int
        let shortChip: String
        let goalTag: String
        let title: String
        let steps: [String]
        let jumpTitle: String
        let jumpTarget: HelpJumpDestination
    }

    private static let missions: [MissionSpec] = [
        MissionSpec(
            id: 1, shortChip: "1. 拆小步", goalTag: "指南 1 / 9 · 愿望页",
            title: "把卡住的大愿望，拆成 2 分钟就能起手的小步",
            steps: [
                "轻点左侧小绿叶圆环即可直接记下完成，无需复杂表单与繁琐确认。",
                "若眼前的事让人发怵，点开愿望可按 2 分钟、30 秒甚至零压力三档拆小起手。",
                "可标记「主要矛盾」「很好处理」或「等待时机」，让清单始终保持轻盈不压迫。"
            ],
            jumpTitle: "前往「愿望」页试试", jumpTarget: .tab(.plans)
        ),
        MissionSpec(
            id: 2, shortChip: "2. 微习惯", goalTag: "指南 2 / 9 · 习惯页",
            title: "把难坚持的习惯，缩成 30 秒顺手起步动作",
            steps: [
                "顶部带「基石」标签的是微步核心习惯，轻点展开可随时回顾行为设计原理。",
                "轻点左侧圆环即可打卡一次；同一天多次打卡自动走轻盈浮条，不打断心流。",
                "为习惯写一句「30 秒起步微步」，状态不好时只做这 30 秒也完全算数。"
            ],
            jumpTitle: "前往「习惯」页打卡", jumpTarget: .tab(.habits)
        ),
        MissionSpec(
            id: 3, shortChip: "3. 生活锚点", goalTag: "指南 3 / 9 · 锚点页",
            title: "把微步挂在固定生活时刻，到点一键完成节拍",
            steps: [
                "利用每天原本就会发生的节点（如起床后、午饭后、睡前）作为自然提示器。",
                "进入锚点详情后可把关联愿望和习惯挂在一起，到点轻点「一键完成本节拍」。",
                "按需开启温和提醒或强提醒，让节奏靠环境带动，不再死磕意志力。"
            ],
            jumpTitle: "前往「锚点」页看看", jumpTarget: .tab(.anchors)
        ),
        MissionSpec(
            id: 4, shortChip: "4. 火漆庆祝", goalTag: "指南 4 / 9 · 分层庆祝仪式",
            title: "L1 轻浮条与翡翠火漆盖章，温柔留住此刻暖意",
            steps: [
                "默认采用「智能分层」：小步连打弹出 2.8 秒轻浮条，随时可点「盖章留念」升格精装海报。",
                "今日首胜、整件愿望或里程碑（第 3/5/10 步）自动展开莫兰迪翡翠火漆卡，右滑或点落印槽即可盖印。",
                "点右上角关闭仅收起海报，已完成步数在勾选瞬间已安全记下，绝不撤销。"
            ],
            jumpTitle: "前往设置 · 定制庆祝节奏", jumpTarget: .settings(.relaxCustom)
        ),
        MissionSpec(
            id: 5, shortChip: "5. 100 步成长树", goalTag: "指南 5 / 9 · 成长树与图鉴",
            title: "1 步长 1 叶，100 步成一棵永不枯萎的森境大树",
            steps: [
                "每走完 1 小步就会长出 1 片真实记录叶，轻点树冠任意叶片可回看当时做了什么并重温庆祝。",
                "10/25/45/65/85 步依次点亮苔藓野菌、青苔石灯、羽雀、茶席与暖灯营地五阶生态。",
                "满 100 步圆满封存并解锁下一大群落（古橡/樱木/红枫/冷杉/翠竹/暖岸椰影），停歇也永不枯萎。"
            ],
            jumpTitle: "打开「微步成长树」", jumpTarget: .growthTree
        ),
        MissionSpec(
            id: 6, shortChip: "6. 节奏洞察", goalTag: "指南 6 / 9 · 洞察页",
            title: "用温和的四维节奏环与 12 周热力足迹看见积累",
            steps: [
                "轻点「节奏分」圆环可展开 7 日节拍、今日动能、愿望推进与 21 日惯性四项拆解。",
                "近 12 周柔和热力足迹按青绿深浅记录步履，没有断签惩罚，只保留你走过的每一次。",
                "支持一键生成个人周报海报或导出结构化文本供自己复盘。"
            ],
            jumpTitle: "前往「洞察」页看看", jumpTarget: .tab(.insights)
        ),
        MissionSpec(
            id: 7, shortChip: "7. 6 维反焦虑陪伴", goalTag: "指南 7 / 9 · 智能温柔陪伴",
            title: "识别积压、徘徊与深夜疲惫，克制轻拂并自动降频",
            steps: [
                "实时感知清单积压、卡壳未拆、反复切屏徘徊、完成未庆祝、深夜卸压与高强度连打 6 维信号。",
                "仅在综合压力分达标时顶部轻柔浮出，同类信号每日至多 1 次，提供一键拆小或温柔肯定。",
                "若你快速滑走或忽略，系统会自动升高安静等级减少打扰，也可随时一键静音。"
            ],
            jumpTitle: "前往设置 · 查看陪伴评估", jumpTarget: .settings(.relaxCustom)
        ),
        MissionSpec(
            id: 8, shortChip: "8. 双模与本地备份", goalTag: "指南 8 / 9 · 外观、感官与备份",
            title: "清晨森雾 / 深森月夜双模护眼，全量 JSON 随身备份",
            steps: [
                "全站画卷、一封信、成长树与庆祝卡均原生支持浅色清晨森雾与深色月夜护眼模式。",
                "所有愿望、习惯、锚点与微步记录均可一键导出为本地 JSON 文件，随时从「文件」恢复。",
                "可按喜好切换 3 档震动触感、微音效风格包及苹果提醒事项 / 系统日历双向同步。"
            ],
            jumpTitle: "前往设置 · 备份与同步", jumpTarget: .settings(.backupSync)
        ),
        MissionSpec(
            id: 9, shortChip: "9. 自定义 AI 接口", goalTag: "指南 9 / 9 · 自带 Key 直连",
            title: "直连个人 DeepSeek / 硅基流动 / 智谱 / 阿里百炼接口",
            steps: [
                "在「设置 → 自定义 AI 接口」轻点常用服务商标签，自动填入兼容 OpenAI 协议的接口地址。",
                "填写个人 API Key 并一键拉取模型，所有请求直接由本机发往你的接口，不经第三方中转。",
                "配置完成后可在愿望拆解、习惯缩小与洞察复盘中按需启用 AI 辅助。"
            ],
            jumpTitle: "前往设置 · 自定义 AI", jumpTarget: .settings(.customAi)
        )
    ]

    @State private var activeId: Int = 1
    @State private var showPrinciple: Bool = false

    // 活态交互微预览状态
    @State private var demoPlanSplit: Bool = false
    @State private var demoHabitChecked: Bool = false
    @State private var demoAnchorDone: Bool = false
    @State private var demoStamped: Bool = false

    private var isDark: Bool { colorScheme == .dark }
    private var currentMission: MissionSpec {
        Self.missions.first(where: { $0.id == activeId }) ?? Self.missions[0]
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 顶部 9 页胶囊导航
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(Self.missions) { m in
                            let selected = m.id == activeId
                            Button {
                                SensoryFeedbackService.shared.selection()
                                withAnimation(BotanicalMotion.pressSpring) {
                                    activeId = m.id
                                }
                            } label: {
                                Text(m.shortChip)
                                    .font(.system(size: 12, weight: selected ? .bold : .semibold))
                                    .foregroundColor(selected ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(selected ? BotanicalTheme.primary : BotanicalTheme.surface)
                                    .clipShape(Capsule())
                                    .overlay(
                                        Capsule()
                                            .stroke(selected ? Color.clear : BotanicalTheme.border, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }

                if showPrinciple {
                    principleDrawer
                        .padding(.horizontal, 16)
                        .padding(.bottom, 10)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(currentMission.goalTag)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(BotanicalTheme.primary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3.5)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())

                        Text(currentMission.title)
                            .font(.system(size: 17.5, weight: .heavy, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .lineSpacing(3)

                        liveInteractivePreview(for: currentMission.id)

                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(Array(currentMission.steps.enumerated()), id: \.offset) { idx, text in
                                HStack(alignment: .top, spacing: 9) {
                                    Text("\(idx + 1)")
                                        .font(.system(size: 10.5, weight: .bold))
                                        .foregroundColor(BotanicalTheme.onPrimary)
                                        .frame(width: 20, height: 20)
                                        .background(BotanicalTheme.primary)
                                        .clipShape(Circle())
                                    Text(text)
                                        .font(.system(size: 13))
                                        .foregroundColor(BotanicalTheme.textSecondary)
                                        .lineSpacing(3.5)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }

                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            let target = currentMission.jumpTarget
                            dismiss()
                            onJump?(target)
                        } label: {
                            HStack {
                                Text(currentMission.jumpTitle)
                                    .font(.system(size: 14, weight: .bold))
                                Spacer()
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 13, weight: .bold))
                            }
                            .foregroundColor(BotanicalTheme.primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(BotanicalTheme.borderStrong, lineWidth: 1)
                            )
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))

                        // 上一页 / 下一页
                        HStack {
                            Button {
                                SensoryFeedbackService.shared.selection()
                                activeId = max(1, activeId - 1)
                            } label: {
                                Label("上一页", systemImage: "chevron.left")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(activeId > 1 ? BotanicalTheme.textPrimary : BotanicalTheme.textHint.opacity(0.45))
                            }
                            .disabled(activeId <= 1)

                            Spacer()

                            Text("\(activeId) / 9")
                                .font(.system(size: 12, weight: .bold))
                                .monospacedDigit()
                                .foregroundColor(BotanicalTheme.textHint)

                            Spacer()

                            Button {
                                SensoryFeedbackService.shared.selection()
                                activeId = min(9, activeId + 1)
                            } label: {
                                HStack(spacing: 4) {
                                    Text("下一页")
                                    Image(systemName: "chevron.right")
                                }
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(activeId < 9 ? BotanicalTheme.primary : BotanicalTheme.textHint.opacity(0.45))
                            }
                            .disabled(activeId >= 9)
                        }
                        .padding(.top, 4)
                    }
                    .padding(16)
                    .background(BotanicalTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 1))
                    .padding(.horizontal, 16)
                    .padding(.bottom, 22)
                }
            }
            .background(BotanicalTheme.canvas.ignoresSafeArea())
            .navigationTitle("微步使用帮助")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        withAnimation(BotanicalMotion.pressSpring) {
                            showPrinciple.toggle()
                        }
                    } label: {
                        Label("原理", systemImage: "lightbulb")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primary)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundColor(BotanicalTheme.primary)
                }
            }
        }
    }

    private var principleDrawer: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("B = MAP 福格微习惯原理")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
                Spacer()
                Button("收起") {
                    withAnimation(BotanicalMotion.pressSpring) { showPrinciple = false }
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(BotanicalTheme.primary)
            }
            principleRow("1. 动作缩小（Ability）：把阻力降到 30 秒就能开动，不靠硬扛意志力。")
            principleRow("2. 锚点提示（Prompt）：挂在每天固定时刻（如起床后）自然触发。")
            principleRow("3. 即时肯定（Celebration）：做完 2 秒内温柔肯定自己，让大脑爱上迈步的轻松感。")
        }
        .padding(12)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 1))
    }

    private func principleRow(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundColor(BotanicalTheme.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BotanicalTheme.surfaceMuted)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    @ViewBuilder
    private func liveInteractivePreview(for id: Int) -> some View {
        switch id {
        case 1:
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 10) {
                    Image(systemName: "leaf.circle.fill")
                        .font(.system(size: 22))
                        .foregroundColor(BotanicalTheme.primary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("整理书桌只留笔记本与水杯")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Text("主要矛盾 · 今天")
                            .font(.system(size: 11))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }
                    Spacer()
                    Button {
                        SensoryFeedbackService.shared.selection()
                        demoPlanSplit.toggle()
                    } label: {
                        Text(demoPlanSplit ? "已拆成 2 步" : "点我试拆")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(BotanicalTheme.warmInk)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(BotanicalTheme.warmBg)
                            .clipShape(Capsule())
                    }
                }
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 12)).foregroundColor(BotanicalTheme.primary)
                    Text("把桌上零散快递袋收走").font(.system(size: 12)).strikethrough().foregroundColor(BotanicalTheme.textHint)
                }
                HStack(spacing: 6) {
                    Image(systemName: "circle").font(.system(size: 12)).foregroundColor(BotanicalTheme.textHint)
                    Text(demoPlanSplit ? "只擦键盘前 10 秒能清完的区域" : "擦干净桌面")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(BotanicalTheme.textPrimary)
                }
            }
            .padding(13)
            .background(BotanicalTheme.surfaceMuted)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

        case 2:
            HStack(spacing: 10) {
                Button {
                    SensoryFeedbackService.shared.selection()
                    demoHabitChecked.toggle()
                } label: {
                    Image(systemName: demoHabitChecked ? "checkmark.circle.fill" : "circle.dashed")
                        .font(.system(size: 24))
                        .foregroundColor(BotanicalTheme.primary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("为自己庆祝一次")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Text("基石")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(BotanicalTheme.warmInk)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(BotanicalTheme.warmBg)
                            .clipShape(Capsule())
                    }
                    Text(demoHabitChecked ? "今日已完成 2 次 · 轻浮条已记下" : "起步微步：站起来深呼吸一口")
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
                Spacer()
            }
            .padding(13)
            .background(BotanicalTheme.surfaceMuted)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

        case 3:
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Text("08:00")
                        .font(.system(size: 15, weight: .heavy, design: .monospaced))
                        .foregroundColor(BotanicalTheme.signal)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("起床后 · 生活节拍")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Text("已关联 1 愿望 · 1 微习惯")
                            .font(.system(size: 11))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }
                    Spacer()
                }
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    demoAnchorDone.toggle()
                } label: {
                    Text(demoAnchorDone ? "本节拍已全部完成" : "一键完成本节拍全部事项")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.onPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8.5)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(Capsule())
                }
            }
            .padding(13)
            .background(BotanicalTheme.surfaceMuted)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

        case 4:
            VStack(spacing: 10) {
                HStack(spacing: 6) {
                    miniChip("L1 轻浮条", warm: false)
                    miniChip("L2 火漆海报", warm: true)
                    miniChip("L3 里程碑", warm: false)
                }
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(BotanicalMotion.pressSpring) { demoStamped.toggle() }
                } label: {
                    HStack {
                        Image("CanopyBirdStamp")
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(width: 38, height: 38)
                            .opacity(demoStamped ? 0.22 : 1.0)
                        Spacer()
                        Text(demoStamped ? "落印完成 · 点我重置体验" : "轻点体验翡翠火漆落印")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                        Spacer()
                        ZStack {
                            Circle()
                                .stroke(style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                                .foregroundColor(BotanicalTheme.gold)
                                .frame(width: 36, height: 36)
                            if demoStamped {
                                ZStack {
                                    Circle()
                                        .fill(Color(hex: 0x245C42).opacity(0.92))
                                        .frame(width: 34, height: 34)
                                        .overlay(Circle().stroke(Color(hex: 0xE9C97B), lineWidth: 1.2))
                                    Image("CanopyBirdStamp")
                                        .resizable()
                                        .interpolation(.high)
                                        .scaledToFit()
                                        .frame(width: 26, height: 26)
                                }
                            } else {
                                Circle()
                                    .fill(BotanicalTheme.gold.opacity(0.24))
                                    .frame(width: 12, height: 12)
                            }
                        }
                    }
                    .padding(.horizontal, 6)
                    .frame(height: 46)
                    .background(Capsule().fill(BotanicalTheme.warmBg.opacity(isDark ? 0.72 : 0.92)))
                    .overlay(Capsule().stroke(BotanicalTheme.gold.opacity(0.5), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            .padding(13)
            .background(BotanicalTheme.surfaceMuted)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

        case 5:
            ZStack(alignment: .bottom) {
                Image(isDark ? "CanopyBiome0OakDark" : "CanopyBiome0OakLight")
                    .resizable()
                    .scaledToFill()
                    .frame(height: 152)
                    .clipped()

                Image("CanopyGrowthTrunkBroadleaf")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 108)
                    .offset(y: -14)

                Image("CanopyGrowthLeafOak")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 72, height: 72)
                    .offset(x: -18, y: -62)

                Image("CanopyGrowthLeafOak")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 74, height: 74)
                    .offset(x: 18, y: -60)

                Image("CanopyGrowthDewBlossom")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 18, height: 18)
                    .offset(x: 6, y: -76)

                HStack {
                    Text("1 步 = 1 叶 · 100 步成树")
                    Spacer()
                    Text("10·25·45·65·85 阶生态")
                        .foregroundColor(BotanicalTheme.primary)
                }
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(BotanicalTheme.surfaceElevated.opacity(0.90))
                .clipShape(Capsule())
                .padding(8)
            }
            .frame(height: 152)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 1))

        case 6:
            HStack(spacing: 14) {
                VStack(spacing: 2) {
                    Text("82")
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .foregroundColor(BotanicalTheme.primary)
                    Text("节奏分")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
                .frame(width: 58, height: 58)
                .overlay(Circle().stroke(BotanicalTheme.primary, lineWidth: 3.5))

                VStack(alignment: .leading, spacing: 6) {
                    Text("近 12 周柔和热力足迹")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 10), spacing: 4) {
                        ForEach(0..<20, id: \.self) { i in
                            let opacities: [Double] = [0.16, 0.36, 0.65, 0.92]
                            RoundedRectangle(cornerRadius: 3)
                                .fill(BotanicalTheme.primary.opacity(opacities[(i * 3 + 1) % 4]))
                                .frame(height: 11)
                        }
                    }
                }
            }
            .padding(13)
            .background(BotanicalTheme.surfaceMuted)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

        case 7:
            HStack(spacing: 10) {
                Image(systemName: "rosette")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(BotanicalTheme.signal)
                    .frame(width: 34, height: 34)
                    .background(BotanicalTheme.signalSoft)
                    .clipShape(Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("今晚不必把清单全做完")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text("6 维识别压力 · 同类每日至多 1 次 · 忽略自动降频")
                        .font(.system(size: 11))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
                Spacer()
            }
            .padding(13)
            .background(BotanicalTheme.surfaceMuted)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

        case 8:
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Label("清晨森雾", systemImage: "sun.max.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Color(hex: 0x1B5E42))
                    Text("温润奶油棉纸 · 柔和日光")
                        .font(.system(size: 10.5))
                        .foregroundColor(Color(hex: 0x485B51))
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(hex: 0xF2F6F1))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Label("深森月夜", systemImage: "moon.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Color(hex: 0x6ECC9E))
                    Text("夜灯棉纸护眼 · 丝绒月雾")
                        .font(.system(size: 10.5))
                        .foregroundColor(Color(hex: 0x9FB2A7))
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(hex: 0x111D17))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

        default:
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    ForEach(["DeepSeek", "硅基流动", "智谱", "阿里百炼"], id: \.self) { name in
                        miniChip(name, warm: name == "DeepSeek")
                    }
                }
                Text("本机直连 OpenAI 兼容接口 · API Key 仅保存于当前设备")
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BotanicalTheme.surfaceMuted)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func miniChip(_ title: String, warm: Bool) -> some View {
        Text(title)
            .font(.system(size: 10.5, weight: .bold))
            .foregroundColor(warm ? BotanicalTheme.warmInk : BotanicalTheme.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3.5)
            .background(warm ? BotanicalTheme.warmBg : BotanicalTheme.primarySoft)
            .clipShape(Capsule())
    }
}
