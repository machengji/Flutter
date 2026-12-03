import SwiftUI

/// 全界面按钮图鉴与使用帮助（按页面分区 + 实时搜索 + 真实按钮样式还原 + Pro 权益标注 + 福格模型速读）
struct HelpSheet: View {
    @Environment(\.dismiss) private var dismiss

    enum GuideSection: String, CaseIterable, Identifiable {
        case all = "全部"
        case global = "全局导航"
        case plans = "愿望"
        case habits = "习惯"
        case anchors = "锚点"
        case insights = "洞察"
        case ritualAndSettings = "庆祝与设置"

        var id: String { rawValue }

        var icon: String {
            switch self {
            case .all: return "square.grid.2x2.fill"
            case .global: return "rectangle.topthird.inset.filled"
            case .plans: return "checkmark.square.fill"
            case .habits: return "circle.dashed.inset.filled"
            case .anchors: return "calendar.badge.clock"
            case .insights: return "chart.bar.fill"
            case .ritualAndSettings: return "sparkles"
            }
        }
    }

    enum PreviewStyle {
        /// 图标徽标（还原图标按钮）
        case iconBadge(symbol: String, tint: Color, bg: Color)
        /// 胶囊按钮（还原带文字的真实胶囊按钮）
        case pill(symbol: String?, label: String, fg: Color, bg: Color)
        /// 交互手势徽标（轻点 / 右滑 / 左滑 / 长按）
        case gesture(symbol: String, label: String, tint: Color)
    }

    struct ButtonGuideItem: Identifiable {
        let id: String
        let section: GuideSection
        let name: String
        let location: String
        let preview: PreviewStyle
        let purpose: String
        let howToUse: String
        let isPro: Bool

        init(
            id: String,
            section: GuideSection,
            name: String,
            location: String,
            preview: PreviewStyle,
            purpose: String,
            howToUse: String,
            isPro: Bool = false
        ) {
            self.id = id
            self.section = section
            self.name = name
            self.location = location
            self.preview = preview
            self.purpose = purpose
            self.howToUse = howToUse
            self.isPro = isPro
        }
    }

    @State private var selectedSection: GuideSection = .all
    @State private var searchText: String = ""
    @State private var showFoggModel: Bool = false

    private static let allGuides: [ButtonGuideItem] = [
        // MARK: - 全局导航
        ButtonGuideItem(
            id: "global_menu",
            section: .global,
            name: "侧边菜单按钮",
            location: "顶部左上角",
            preview: .iconBadge(symbol: "line.3.horizontal", tint: BotanicalTheme.primaryDark, bg: BotanicalTheme.primarySoft),
            purpose: "打开侧边抽屉，集中进入全局搜索、档案库、设置与同步、微步 Pro 会员与使用帮助。",
            howToUse: "轻点左上角圆形菜单图标即可拉出抽屉；点击空白遮罩或向左轻滑可关闭。"
        ),
        ButtonGuideItem(
            id: "global_pro_pill",
            section: .global,
            name: "获取 PRO 悬浮胶囊",
            location: "顶部正中央（免费版显示）",
            preview: .pill(symbol: "leaf.fill", label: "获取 PRO", fg: BotanicalTheme.primaryDark, bg: BotanicalTheme.primarySoft),
            purpose: "快速查看微步 Pro 权益（苹果提醒/日历同步、AI 拆解剖析、导出给 AI 分析）并开通订阅。",
            howToUse: "轻点直接打开会员订购页；开通 Pro 后顶部中央会自动变为极简日期标题。"
        ),
        ButtonGuideItem(
            id: "global_today_tree",
            section: .global,
            name: "今日发光 & 成长树入口",
            location: "顶部右上角",
            preview: .pill(symbol: "leaf.fill", label: "今日 +7", fg: BotanicalTheme.primaryDark, bg: Color(hex: 0xE2F2E7)),
            purpose: "实时显示今天累计完成的微行动次数，并作为全屏「成长树 / 星籽罐」的入口。",
            howToUse: "轻点进入全屏成长树，回看每一次行动点亮的星籽与成长记录。"
        ),
        ButtonGuideItem(
            id: "global_dock_tabs",
            section: .global,
            name: "底部四页切换栏",
            location: "屏幕最底部左侧",
            preview: .pill(symbol: "checkmark.square.fill", label: "愿望 · 习惯 · 锚点 · 洞察", fg: .white, bg: BotanicalTheme.primary),
            purpose: "在「愿望」「习惯」「锚点」「洞察」四个核心视图之间自由切换。",
            howToUse: "轻点对应图标切换页面；从「洞察」页点击陈旧愿望或习惯时会自动跳回对应页面并定位展开。"
        ),
        ButtonGuideItem(
            id: "global_fab_add",
            section: .global,
            name: "新建悬浮加号按钮",
            location: "屏幕最底部右下角",
            preview: .iconBadge(symbol: "plus", tint: .white, bg: BotanicalTheme.primary),
            purpose: "快速新增一条当前页面对应的事项（愿望页新建愿望、习惯页新建习惯、锚点页新建时间锚点）。",
            howToUse: "在任意页面轻点右下角绿色圆形「+」按钮，填写简短标题即可创建。"
        ),
        ButtonGuideItem(
            id: "global_banner_tap",
            section: .global,
            name: "顶部水彩风景横幅",
            location: "愿望 / 习惯 / 锚点页顶部",
            preview: .gesture(symbol: "hand.tap.fill", label: "轻点换景", tint: Color(hex: 0x3D7A5B)),
            purpose: "随早 / 午 / 晚时段自动切换 18 幅日系水彩插画，小芽与环境光影融合陪伴你。",
            howToUse: "轻点横幅插画区域，可在当前时段的 2 套水彩风景之间随时切换。"
        ),

        // MARK: - 愿望页
        ButtonGuideItem(
            id: "plan_check",
            section: .plans,
            name: "完成打勾圆框",
            location: "愿望卡片左侧",
            preview: .iconBadge(symbol: "checkmark", tint: .white, bg: BotanicalTheme.primary),
            purpose: "标记这条愿望或微步骤已完成，并立即触发高光庆祝仪式与星籽入罐。",
            howToUse: "轻点左侧打勾框即可完成；若已展开子步骤，优先勾选最前面 2 分钟能动手的微步骤。"
        ),
        ButtonGuideItem(
            id: "plan_expand_sub",
            section: .plans,
            name: "展开卡片 & 添加微步骤",
            location: "轻点愿望卡片主体",
            preview: .iconBadge(symbol: "chevron.right", tint: BotanicalTheme.primaryDark, bg: BotanicalTheme.primarySoft),
            purpose: "展开操作托盘，手动拆出 2 分钟就能动手的小步骤，或查看已有子步骤进度。",
            howToUse: "轻点愿望标题展开卡片，在输入框写下超小下一步并点右侧「+」添加，子步骤会自动前置方便先做。"
        ),
        ButtonGuideItem(
            id: "plan_ai_breakdown",
            section: .plans,
            name: "AI 拆微步骤按钮",
            location: "愿望卡片展开区",
            preview: .pill(symbol: "wand.and.stars", label: "AI拆微步骤", fg: BotanicalTheme.primaryDark, bg: BotanicalTheme.primarySoft),
            purpose: "把觉得太大、卡住不想动的目标，由 AI 一键拆出 3–5 个 2 分钟可动手的微步骤。",
            howToUse: "展开愿望卡片点击「AI拆微步骤」，勾选喜欢的建议后一键加入列表（需开通微步 Pro 并配置自定义 AI 接口）。",
            isPro: true
        ),
        ButtonGuideItem(
            id: "plan_main_contradiction",
            section: .plans,
            name: "设为「主要矛盾」",
            location: "愿望卡片右滑 / 展开区",
            preview: .gesture(symbol: "flame.fill", label: "右滑 / 置顶焦点", tint: Color(hex: 0xD97736)),
            purpose: "把当下最关键、最想优先攻克的愿望标为「主要矛盾」，置顶聚焦并纳入洞察页重点追踪。",
            howToUse: "向右滑动愿望卡片或在展开区点击标记；再次操作可取消标记。"
        ),
        ButtonGuideItem(
            id: "plan_easy_handle",
            section: .plans,
            name: "标记「很好处理」",
            location: "长按愿望卡片 / 展开区",
            preview: .gesture(symbol: "bolt.fill", label: "长按标记", tint: Color(hex: 0x2D6A4F)),
            purpose: "给顺手 1–2 分钟就能解决的小事贴上「很好处理」标签，方便碎片时间快速清掉。",
            howToUse: "长按进行中的愿望卡片，在弹出菜单中选择标记或取消「很好处理」。"
        ),
        ButtonGuideItem(
            id: "plan_stale_hint",
            section: .plans,
            name: "「太难了？拆小一点」与「等待时机」",
            location: "停留多日的愿望卡片内",
            preview: .pill(symbol: "hourglass", label: "等待时机", fg: Color(hex: 0x8A5A2B), bg: Color(hex: 0xFBF2E4)),
            purpose: "温柔提醒你卡住往往不是懒，而是目标太大；若只是时间未到，也可标记「等待时机」免打扰。",
            howToUse: "点提示可展开拆小步骤；如果确实要等特定日期再做，点「等待时机」即可收起拆小提示。"
        ),
        ButtonGuideItem(
            id: "plan_detail_ai",
            section: .plans,
            name: "愿望详情 & AI 深度剖析",
            location: "愿望卡片展开区「详情」",
            preview: .iconBadge(symbol: "brain.head.profile", tint: BotanicalTheme.primaryDark, bg: BotanicalTheme.primarySoft),
            purpose: "针对单个卡壳愿望，让 AI 从福格模型（动机 / 能力 / 提示）角度诊断阻力并给破局建议。",
            howToUse: "展开卡片点击详情按钮进入剖析页即可自动诊断（需开通微步 Pro 并配置自定义 AI 接口）。",
            isPro: true
        ),
        ButtonGuideItem(
            id: "plan_reminder_sync",
            section: .plans,
            name: "同步到 iOS 提醒事项",
            location: "愿望卡片操作栏",
            preview: .iconBadge(symbol: "bell.badge.fill", tint: Color(hex: 0x1D4432), bg: Color(hex: 0xE2F2E7)),
            purpose: "把单条愿望写入苹果系统「提醒事项」并设好提醒时间，勾选完成后两边自动同步。",
            howToUse: "点击提醒图标设置时间即可同步到系统提醒事项（需开通微步 Pro）。",
            isPro: true
        ),

        // MARK: - 习惯页
        ButtonGuideItem(
            id: "habit_check",
            section: .habits,
            name: "彩蝶蜕变打卡框",
            location: "微习惯卡片左侧",
            preview: .iconBadge(symbol: "checkmark", tint: .white, bg: Color(hex: 0x2F7A67)),
            purpose: "轻点立即完成一次微习惯打卡，累加今日与总次数并触发庆祝发光。",
            howToUse: "每天做完一次微习惯就点一下左侧圆角方框；同一习惯一天内支持多次打卡累加。"
        ),
        ButtonGuideItem(
            id: "habit_starter_step",
            section: .habits,
            name: "30 秒起步微步设置",
            location: "展开微习惯卡片",
            preview: .pill(symbol: "leaf.fill", label: "起步微步", fg: Color(hex: 0x1E5649), bg: Color(hex: 0xE1F3EE)),
            purpose: "把难坚持的习惯缩小成 30 秒就能完成的超低门槛动作（例如「跑步」缩成「换上跑鞋」）。",
            howToUse: "轻点习惯卡片展开，在输入框写下起步微步并保存，它会常驻展示在习惯标题下方。"
        ),
        ButtonGuideItem(
            id: "habit_ai_shrink",
            section: .habits,
            name: "AI 缩小按钮",
            location: "微习惯卡片展开区",
            preview: .pill(symbol: "arrow.down.right.and.arrow.up.left", label: "AI 缩小", fg: BotanicalTheme.primaryDark, bg: BotanicalTheme.primarySoft),
            purpose: "不知道怎么把习惯变小时，让 AI 一次给出 3 个零阻力的超轻松起步微步。",
            howToUse: "展开习惯卡片点「AI 缩小」，在生成的 3 条建议中点选最顺手的一条即自动填入（需微步 Pro）。",
            isPro: true
        ),
        ButtonGuideItem(
            id: "habit_cornerstone",
            section: .habits,
            name: "「基石」习惯与停用/归档",
            location: "微习惯卡片标题旁 / 展开区",
            preview: .pill(symbol: "pin.fill", label: "基石", fg: Color(hex: 0x9A6108), bg: Color(hex: 0xFEF3C7)),
            purpose: "基石习惯是微步精选的核心正向微习惯，展开可查看「基石原理与说明」；普通习惯支持停用或删除。",
            howToUse: "展开普通习惯可编辑、停用（移入档案库保留记录）或删除；基石习惯默认保护不可误删。"
        ),

        // MARK: - 锚点页
        ButtonGuideItem(
            id: "anchor_quick_jump",
            section: .anchors,
            name: "最近锚点直达胶囊",
            location: "锚点页顶部横幅下方",
            preview: .pill(symbol: "clock.fill", label: "下一节拍 · 直达", fg: Color(hex: 0x7A4B1E), bg: Color(hex: 0xFBF0E2)),
            purpose: "实时算出离现在最近的 2 个生活时间锚点（刚过去与即将到来），一目了然。",
            howToUse: "轻点任意胶囊，页面会自动滚动定位并短暂高亮对应的锚点卡片。"
        ),
        ButtonGuideItem(
            id: "anchor_detail_bind",
            section: .anchors,
            name: "锚点详情 · 绑定与一键完成",
            location: "轻点任意时间锚点卡片",
            preview: .pill(symbol: "checkmark.circle.fill", label: "一键全部完成", fg: .white, bg: BotanicalTheme.primary),
            purpose: "将固定生活节点（如「早起喝水后」「睡前」）与愿望、微习惯绑定，到点提醒自然触发。",
            howToUse: "点开锚点卡片，可开关定时通知、点「+」绑定愿望/习惯；做完这一组时点「一键全部完成」一次庆祝。"
        ),
        ButtonGuideItem(
            id: "anchor_swipe_delete",
            section: .anchors,
            name: "左滑删除时间锚点",
            location: "向左滑动锚点卡片",
            preview: .gesture(symbol: "trash.fill", label: "左滑删除", tint: Color(hex: 0xC44536)),
            purpose: "快速移除不再需要的时间锚点及对应定时提醒，不会删除已关联的愿望与习惯。",
            howToUse: "向左滑动任意锚点卡片，点击「删除锚点」并在确认弹窗中确认即可。"
        ),

        // MARK: - 洞察页
        ButtonGuideItem(
            id: "insight_ring",
            section: .insights,
            name: "双环节奏分圆环",
            location: "洞察页顶部大卡左侧",
            preview: .gesture(symbol: "chart.pie.fill", label: "轻点看拆解", tint: BotanicalTheme.primary),
            purpose: "综合近 7 天活跃、连续天数与今日进度算出你的当前节奏分与状态阶段。",
            howToUse: "轻点圆环即可展开/收起节奏分的详细构成指标，以及「今日轨迹」各时段变化。"
        ),
        ButtonGuideItem(
            id: "insight_export_menu",
            section: .insights,
            name: "「导出」下拉菜单胶囊",
            location: "洞察页顶部大卡右上角",
            preview: .pill(symbol: "square.and.arrow.up", label: "导出", fg: BotanicalTheme.primaryDark, bg: BotanicalTheme.primarySoft),
            purpose: "收纳两项复盘分享能力：「导出给 AI 分析」（Pro）与「生成周报海报」（免费）。",
            howToUse: "轻点右上角「导出」胶囊，在下拉菜单里按需选择：选「生成周报海报」可直接存图分享；选「导出给 AI 分析」可生成精简复盘数据。"
        ),
        ButtonGuideItem(
            id: "insight_ai_export",
            section: .insights,
            name: "导出给 AI 分析（复制 / 分享 .md）",
            location: "洞察页「导出」菜单内",
            preview: .pill(symbol: "sparkles", label: "导出给 AI 分析", fg: BotanicalTheme.primaryDark, bg: BotanicalTheme.primarySoft),
            purpose: "按近 7 天 / 30 天 / 全部导出无杂音的 Markdown 基础数据，并可选附带专业复盘提示词。",
            howToUse: "点底部绿色「一键复制发给 AI」直接粘贴给 ChatGPT / DeepSeek / 豆包；点左下角圆形分享按钮可导出 .md 文件（需微步 Pro）。",
            isPro: true
        ),
        ButtonGuideItem(
            id: "insight_segments",
            section: .insights,
            name: "总览 / 愿望 / 习惯三段切换",
            location: "洞察页大卡下方",
            preview: .pill(symbol: nil, label: "总览 · 愿望 · 习惯", fg: .white, bg: BotanicalTheme.primary),
            purpose: "分别查看 12 周发光热力图与趋势柱状图、愿望结构与陈旧排行、习惯本周打卡矩阵。",
            howToUse: "热力图支持轻点任意小方格查看当日步数；在愿望/习惯分段点击任意一条排名卡片，会直接跳回主列表定位到该条目。"
        ),

        // MARK: - 庆祝与设置
        ButtonGuideItem(
            id: "ritual_stamp",
            section: .ritualAndSettings,
            name: "庆祝仪式滑轨 / 蜡封印章",
            location: "完成任意行动弹出的庆祝页",
            preview: .gesture(symbol: "seal.fill", label: "右滑 / 长按发光", tint: Color(hex: 0xC68314)),
            purpose: "用 1–2 秒仪式感把「我做到了」的正向多巴胺刻进大脑，可自由切换火漆盖章、春风花瓣、森系花信三种样式。",
            howToUse: "火漆盖章版向右拖动小芽到底部自动落印；春风花瓣/森系花信版按住印章即可发光；右上角可关闭或导出海报。"
        ),
        ButtonGuideItem(
            id: "relax_guard",
            section: .ritualAndSettings,
            name: "智能放松守护提醒",
            location: "高频连打 / 深夜 / 犹豫时自动触发",
            preview: .iconBadge(symbol: "cup.and.saucer.fill", tint: Color(hex: 0x3A6B52), bg: Color(hex: 0xE7F4EC)),
            purpose: "提醒你「不一定要完成任务 · 累了先放松」，给出 3 条即刻可做的放松微建议，避免打卡内耗。",
            howToUse: "出现弹窗时可放心休息一会儿，系统内置每日上限与冷却时间，绝不频繁打扰。"
        ),
        ButtonGuideItem(
            id: "settings_apple_sync",
            section: .ritualAndSettings,
            name: "苹果提醒事项 & 系统日历同步",
            location: "侧边栏 → 设置与同步",
            preview: .iconBadge(symbol: "calendar.badge.clock", tint: BotanicalTheme.primaryDark, bg: BotanicalTheme.primarySoft),
            purpose: "自动双向同步待办愿望与 iOS 提醒事项，并将每次微行动完成足迹自动写入系统日历。",
            howToUse: "进入「设置与同步」打开对应开关，也可随时点击「立即执行双向同步」（需开通微步 Pro）。",
            isPro: true
        ),
        ButtonGuideItem(
            id: "settings_custom_ai",
            section: .ritualAndSettings,
            name: "自定义 AI 接口（BYOK）",
            location: "侧边栏 → 设置与同步",
            preview: .iconBadge(symbol: "key.fill", tint: Color(hex: 0xB45309), bg: Color(hex: 0xFEF3C7)),
            purpose: "填入你自己的 DeepSeek / OpenAI 兼容接口地址与 API Key，直连驱动全站 AI 拆解与剖析。",
            howToUse: "选择预设或填入接口与 Key，点「获取模型」自动拉取列表，再点「测试连接」验证即可（需开通微步 Pro，Key 仅存本地）。",
            isPro: true
        ),
        ButtonGuideItem(
            id: "settings_backup",
            section: .ritualAndSettings,
            name: "JSON 备份导出与恢复",
            location: "侧边栏 → 设置与同步底部",
            preview: .iconBadge(symbol: "externaldrive.badge.checkmark", tint: BotanicalTheme.primaryDark, bg: BotanicalTheme.primarySoft),
            purpose: "将本地全部愿望、微习惯、时间锚点与成长树记录导出为 JSON 文件，换机或重装随时一键恢复。",
            howToUse: "点「导出完整备份」存到系统文件或 iCloud；需要恢复时点「从备份恢复」选择对应 JSON 文件即可。"
        )
    ]

    private var filteredGuides: [ButtonGuideItem] {
        let keyword = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return Self.allGuides.filter { item in
            let sectionMatch = (selectedSection == .all) || (item.section == selectedSection)
            guard sectionMatch else { return false }
            if keyword.isEmpty { return true }
            return item.name.lowercased().contains(keyword)
                || item.location.lowercased().contains(keyword)
                || item.purpose.lowercased().contains(keyword)
                || item.howToUse.lowercased().contains(keyword)
                || item.section.rawValue.lowercased().contains(keyword)
                || (keyword == "pro" && item.isPro)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 顶部搜索框 + 页面分组筛选栏（吸顶）
                VStack(spacing: 10) {
                    searchBar
                    sectionFilterBar
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 10)
                .background(BotanicalTheme.backgroundTop.opacity(0.96))

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        // 顶部使用速览提示条
                        if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && selectedSection == .all {
                            introSummaryBanner
                        }

                        if filteredGuides.isEmpty {
                            emptySearchState
                        } else {
                            // 结果计数
                            HStack {
                                Text(selectedSection == .all ? "全界面按钮与手势说明" : "\(selectedSection.rawValue) · 按钮说明")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                                Spacer()
                                Text("共 \(filteredGuides.count) 项")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundColor(BotanicalTheme.textHint)
                            }
                            .padding(.horizontal, 2)

                            LazyVStack(spacing: 12) {
                                ForEach(filteredGuides) { item in
                                    buttonGuideCard(item)
                                }
                            }
                        }

                        // 底部可折叠：福格微习惯行为模型速读
                        foggModelAccordion
                            .padding(.top, 4)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 6)
                    .padding(.bottom, 28)
                }
            }
            .background(BotanicalTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("界面按钮图鉴与帮助")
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

    // MARK: - Subviews

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(BotanicalTheme.textHint)

            TextField("搜索按钮、手势或功能（如：导出、AI、右滑）", text: $searchText)
                .font(.system(size: 13.5))
                .foregroundColor(BotanicalTheme.textPrimary)
                .submitLabel(.search)

            if !searchText.isEmpty {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundColor(BotanicalTheme.textHint)
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 40)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(BotanicalTheme.border, lineWidth: 1)
        )
    }

    private var sectionFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(GuideSection.allCases) { sec in
                    let isSelected = selectedSection == sec
                    Button {
                        SensoryFeedbackService.shared.selection()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                            selectedSection = sec
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: sec.icon)
                                .font(.system(size: 11, weight: .bold))
                            Text(sec.rawValue)
                                .font(.system(size: 12.5, weight: isSelected ? .bold : .semibold))
                                .lineLimit(1)
                        }
                        .foregroundColor(isSelected ? .white : BotanicalTheme.textSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(isSelected ? BotanicalTheme.primary : BotanicalTheme.surface)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(isSelected ? Color.clear : BotanicalTheme.border, lineWidth: 0.9)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 1)
        }
    }

    private var introSummaryBanner: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: "book.pages.fill")
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(BotanicalTheme.primary)
                .frame(width: 36, height: 36)
                .background(BotanicalTheme.primarySoft)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text("每个按钮怎么用，一查就会")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Text("下方按页面整理了微步所有可见按钮与隐藏手势（轻点换景、右滑置顶、长按标记等），带金色 Pro 徽章的条目为微步 Pro 专属能力。")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(BotanicalTheme.primarySoft.opacity(0.42))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(BotanicalTheme.primary.opacity(0.22), lineWidth: 1)
        )
    }

    private func buttonGuideCard(_ item: ButtonGuideItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            // 顶部：真实样式预览 + 名称 + 位置 + Pro 标注
            HStack(alignment: .center, spacing: 10) {
                previewView(for: item.preview)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(item.name)
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .lineLimit(2)
                        if item.isPro {
                            HStack(spacing: 2) {
                                Image(systemName: "crown.fill")
                                    .font(.system(size: 8.5, weight: .bold))
                                Text("Pro")
                                    .font(.system(size: 9.5, weight: .heavy))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(BotanicalTheme.accentWarm)
                            .clipShape(Capsule())
                        }
                    }

                    HStack(spacing: 5) {
                        Text(item.section.rawValue)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(BotanicalTheme.primarySoft.opacity(0.85))
                            .clipShape(Capsule())

                        Text("位置：\(item.location)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(BotanicalTheme.textHint)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }

            // 干嘛的
            HStack(alignment: .top, spacing: 6) {
                Text("作用")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(BotanicalTheme.primarySoft.opacity(0.65))
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                Text(item.purpose)
                    .font(.system(size: 12.5))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // 怎么使用
            HStack(alignment: .top, spacing: 6) {
                Text("用法")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(Color(hex: 0x8A5A2B))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color(hex: 0xFBF0E2))
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                Text(item.howToUse)
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(BotanicalTheme.border, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func previewView(for style: PreviewStyle) -> some View {
        switch style {
        case .iconBadge(let symbol, let tint, let bg):
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(tint)
                .frame(width: 40, height: 40)
                .background(bg)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

        case .pill(let symbol, let label, let fg, let bg):
            HStack(spacing: 4) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 10.5, weight: .bold))
                }
                Text(label)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .lineLimit(1)
            }
            .foregroundColor(fg)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(bg)
            .clipShape(Capsule())
            .fixedSize(horizontal: true, vertical: false)

        case .gesture(let symbol, let label, let tint):
            VStack(spacing: 2) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .bold))
                Text(label)
                    .font(.system(size: 9.5, weight: .bold))
                    .lineLimit(1)
            }
            .foregroundColor(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(tint.opacity(0.12))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(tint.opacity(0.28), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
            )
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .fixedSize(horizontal: true, vertical: false)
        }
    }

    private var emptySearchState: some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass.circle")
                .font(.system(size: 32))
                .foregroundColor(BotanicalTheme.textHint)
            Text("没有找到匹配的按钮说明")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)
            Text("试试换个关键词，比如「导出」「右滑」「AI」或切换到「全部」分类")
                .font(.system(size: 12))
                .foregroundColor(BotanicalTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
    }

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
                    Text("背后的设计原理：福格微习惯行为模型")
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
                    principleRow(step: "1. 变小（能力）", desc: "不想动时把愿望拆成 2 分钟微步骤，把习惯缩成 30 秒起步微步，降低启动阻力。")
                    principleRow(step: "2. 绑定（提示）", desc: "把微行动挂在「起床」「午饭后」「睡前」等固定生活锚点上，到点自然触发。")
                    principleRow(step: "3. 庆祝（发光）", desc: "做完立刻盖章或长按庆祝 1 秒，让大脑记住正向成就感；累了就先放松，不和自己较劲。")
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
