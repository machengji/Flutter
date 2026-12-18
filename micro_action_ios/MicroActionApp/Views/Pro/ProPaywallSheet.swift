import SwiftUI
import StoreKit

/// 原生 StoreKit 2 微步 Pro 会员订购页（月度 / 年度 / 终身买断 + 场景上下文高亮 + 恢复购买 + 订阅管理 + 测试期开关）
struct ProPaywallSheet: View {
    let context: ProPaywallContext

    @EnvironmentObject private var proStore: ProStoreService
    @Environment(\.dismiss) private var dismiss

    @State private var selectedPlanId: String = ProPlanOption.yearlyId
    @State private var isProcessing: Bool = false
    @State private var feedbackText: String? = nil
    @State private var feedbackIsSuccess: Bool = false
    @State private var showLegalSheet: Bool = false
    @State private var showSettingsSheet: Bool = false
    @State private var showManageSubscriptions: Bool = false

    init(context: ProPaywallContext = .general) {
        self.context = context
    }

    private let benefits: [(icon: String, title: String, desc: String)] = [
        (
            "calendar.badge.clock",
            "iOS 提醒事项双向同步 & 系统日历足迹",
            "待办愿望与系统提醒事项实时双向对齐，每次微行动完成自动在系统日历记录成长足迹"
        ),
        (
            "doc.text.magnifyingglass",
            "一键导出给 AI 分析记录",
            "按近 7 天 / 30 天 / 全部生成精简结构化成长数据与复盘提示词，直接发给 AI 深度诊断"
        ),
        (
            "list.bullet.indent",
            "全站 AI 助手（拆解 · 降维 · 剖析 · 夸夸）",
            "大目标一键拆成 2 分钟微步骤、微习惯智能降维起步、单个愿望阻力剖析与 AI 专属夸夸官"
        ),
        (
            "key.fill",
            "本地自定义 AI 接口直连",
            "支持 DeepSeek、OpenAI 兼容接口与自定义模型，API Key 仅保存在本机设备，无中转更安心"
        )
    ]

    private var selectedOption: ProPlanOption {
        ProPlanOption.defaults.first(where: { $0.productId == selectedPlanId }) ?? ProPlanOption.defaults[1]
    }

    private var primaryButtonTitle: String {
        if proStore.isLifetimeActive {
            return "已尊享终身微步 Pro"
        }
        if proStore.isPro && proStore.activePlanId == selectedPlanId {
            return "当前已开通 \(selectedOption.title)"
        }
        if proStore.isPro && proStore.activePlanId == "preview_mode" {
            return "当前为测试期 Pro 体验"
        }
        if let price = proStore.realDisplayPrice(for: selectedOption) {
            return selectedOption.isLifetime
                ? "立即买断微步 Pro · \(price)"
                : "立即开通 \(selectedOption.title) · \(price)\(selectedOption.periodLabel)"
        }
        return selectedOption.isLifetime
            ? "立即买断微步 Pro"
            : "立即开通 \(selectedOption.title)"
    }

    private var isPrimaryButtonDisabled: Bool {
        if isProcessing { return true }
        if proStore.isLifetimeActive { return true }
        if proStore.isPro && (proStore.activePlanId == selectedPlanId || proStore.activePlanId == "preview_mode") {
            return true
        }
        return false
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    heroHeaderCard

                    // 若是从具体功能拦截跳转进来，展示对应功能解锁提示横幅
                    if !proStore.isPro, let title = context.bannerTitle, let subtitle = context.bannerSubtitle {
                        contextBannerCard(title: title, subtitle: subtitle)
                    }

                    // 已开通会员状态卡
                    if proStore.isPro {
                        activeMembershipStatusCard
                    }

                    // 4 大真实权益列表（命中当前跳转来源时自动高亮）
                    benefitsSectionCard

                    // 自定义 AI 接口透明说明（BYOK）
                    byokNoticeCard

                    // 三档套餐选择（月度 ¥8 / 年度 ¥48 推荐 / 终身买断 ¥98）
                    planOptionsSection

                    // 主订购按钮
                    Button {
                        handlePurchase()
                    } label: {
                        HStack(spacing: 8) {
                            if isProcessing {
                                ProgressView().tint(.white)
                            } else if proStore.isPro && isPrimaryButtonDisabled {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 15, weight: .bold))
                            }
                            Text(primaryButtonTitle)
                                .font(.system(size: 15.5, weight: .bold, design: .rounded))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(
                            isPrimaryButtonDisabled
                                ? LinearGradient(
                                    colors: [BotanicalTheme.primary.opacity(0.62), BotanicalTheme.primaryDark.opacity(0.62)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                                : BotanicalTheme.primaryGradient
                        )
                        .clipShape(Capsule())
                        .shadow(color: BotanicalTheme.primary.opacity(isPrimaryButtonDisabled ? 0.08 : 0.24), radius: 12, y: 5)
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                    .disabled(isPrimaryButtonDisabled)

                    if let msg = feedbackText {
                        HStack(spacing: 6) {
                            Image(systemName: feedbackIsSuccess ? "checkmark.circle.fill" : "info.circle.fill")
                                .font(.system(size: 12.5, weight: .bold))
                            Text(msg)
                                .font(.system(size: 12, weight: .medium))
                                .multilineTextAlignment(.leading)
                        }
                        .foregroundColor(feedbackIsSuccess ? BotanicalTheme.primaryDark : Color(hex: 0x9A5B13))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            (feedbackIsSuccess ? BotanicalTheme.primarySoft : Color(hex: 0xFEF3C7))
                                .opacity(0.75)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    // 测试期本地体验开关（受编译期 Info.plist 的 ENABLE_PRO_PREVIEW 控制，正式提审设为 NO 自动隐藏）
                    if proStore.allowPreviewToggle {
                        previewToggleCard
                    }

                    // App Store 审核强制要求：恢复购买 + 管理订阅 + 隐私政策与用户协议 + 自动续期条款
                    footerLegalSection
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
            }
            .background(BotanicalTheme.backgroundTop.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 22))
                            .foregroundColor(BotanicalTheme.textHint)
                            .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("关闭")
                }
            }
            .task {
                if proStore.storeProducts.isEmpty {
                    await proStore.loadProducts()
                }
                await proStore.refreshEntitlements()
            }
            .sheet(isPresented: $showLegalSheet) {
                LegalSheet()
            }
            .sheet(isPresented: $showSettingsSheet) {
                SettingsSheet()
            }
            .manageSubscriptionsSheet(isPresented: $showManageSubscriptions)
        }
        .liquidGlassSheet(detents: [.large], cornerRadius: BotanicalRadius.sheet)
    }

    // MARK: - Subviews

    private var heroHeaderCard: some View {
        ZStack(alignment: .leading) {
            Image("CanopyProHeroGold")
                .resizable()
                .scaledToFill()
                .frame(height: 152)
                .clipped()

            LinearGradient(
                stops: [
                    .init(color: Color(hex: 0x102A1E).opacity(0.86), location: 0.0),
                    .init(color: Color(hex: 0x1B4332).opacity(0.48), location: 0.58),
                    .init(color: Color.clear, location: 1.0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "crown.fill")
                        .font(.system(size: 15))
                        .foregroundColor(Color(hex: 0xFFE08A))
                    Text(proStore.isPro ? "已尊享微步 Pro" : "升级微步 Pro")
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                }
                Text("解锁苹果提醒与日历双向同步\n及全站 AI 拆解与复盘导出能力")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.90))
                    .lineSpacing(4)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 152)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.28), lineWidth: 1)
        )
        .shadow(color: BotanicalTheme.primaryDark.opacity(0.20), radius: 16, y: 8)
    }

    private func contextBannerCard(title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: context.icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .frame(width: 32, height: 32)
                .background(BotanicalTheme.primarySoft)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(2.5)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(13)
        .background(BotanicalTheme.primarySoft.opacity(0.42))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(BotanicalTheme.primary.opacity(0.32), lineWidth: 1)
        )
    }

    private var activeMembershipStatusCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 20))
                .foregroundColor(BotanicalTheme.primary)
                .frame(width: 38, height: 38)
                .background(BotanicalTheme.primarySoft.opacity(0.75))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text("当前权益：\(proStore.activePlanDisplayName)")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                if proStore.isLifetimeActive {
                    Text("终身买断已生效 · 永久使用全部 Pro 权益")
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                } else if let expireText = proStore.formattedExpirationDate {
                    Text("有效期至 \(expireText) · 可随时在系统订阅中管理")
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                } else if proStore.activePlanId == "preview_mode" {
                    Text("当前处于测试期体验模式 · 已开放全部 Pro 功能")
                        .font(.system(size: 11.5))
                        .foregroundColor(Color(hex: 0xB45309))
                } else {
                    Text("全部苹果生态同步与 AI 能力已解锁")
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }

            Spacer(minLength: 0)

            if proStore.hasStoreSubscription {
                Button("管理订阅") {
                    SensoryFeedbackService.shared.lightTap()
                    showManageSubscriptions = true
                }
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())
            }
        }
        .padding(14)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(BotanicalTheme.primary.opacity(0.28), lineWidth: 1.1)
        )
    }

    private var benefitsSectionCard: some View {
        VStack(spacing: 10) {
            ForEach(Array(benefits.enumerated()), id: \.element.title) { idx, item in
                let isHighlighted = !proStore.isPro && context.highlightedBenefitIndex == idx
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: item.icon)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(isHighlighted ? .white : BotanicalTheme.primary)
                        .frame(width: 36, height: 36)
                        .background(isHighlighted ? BotanicalTheme.primary : BotanicalTheme.primarySoft.opacity(0.6))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(item.title)
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundColor(BotanicalTheme.textPrimary)
                            if isHighlighted {
                                Text("当前所需")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(BotanicalTheme.accentWarm)
                                    .clipShape(Capsule())
                            }
                        }
                        Text(item.desc)
                            .font(.system(size: 11.5))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .lineSpacing(2.5)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(isHighlighted ? 10 : 4)
                .background(isHighlighted ? BotanicalTheme.primarySoft.opacity(0.35) : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(14)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 1))
    }

    private var byokNoticeCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "key.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(Color(hex: 0xC68314))
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 5) {
                Text("AI 拆解与剖析需配合自定义 AI 接口")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Text("开通微步 Pro 后，前往「设置与同步 → 自定义 AI 接口」填入您自己的 API Key 与模型即可使用；「导出给 AI 分析」则无需 Key，开通后直接一键导出。")
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                if proStore.isPro {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        showSettingsSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Text("前往配置自定义 AI")
                                .font(.system(size: 11.5, weight: .bold))
                            Image(systemName: "arrow.right")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(BotanicalTheme.primary)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
                    .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(BotanicalTheme.warmBg)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(BotanicalTheme.warmBorder, lineWidth: 1)
        )
    }

    private var planOptionsSection: some View {
        VStack(spacing: 10) {
            HStack {
                Text("选择订阅方案")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                Spacer()
                if proStore.isLoadingProducts {
                    HStack(spacing: 4) {
                        ProgressView().scaleEffect(0.65)
                        Text("同步商店价格...")
                            .font(.system(size: 11))
                            .foregroundColor(BotanicalTheme.textHint)
                    }
                } else if proStore.storeProducts.isEmpty {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        Task { await proStore.loadProducts() }
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10, weight: .bold))
                            Text("刷新商店价格")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundColor(BotanicalTheme.primary)
                    }
                }
            }
            .padding(.horizontal, 2)

            ForEach(ProPlanOption.defaults) { option in
                let selected = selectedPlanId == option.productId
                let isCurrentPlan = proStore.activePlanId == option.productId
                Button {
                    SensoryFeedbackService.shared.selection()
                    selectedPlanId = option.productId
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text(option.title)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                Text(isCurrentPlan ? "当前方案" : option.badge)
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor((option.isRecommended || isCurrentPlan) ? .white : BotanicalTheme.primaryDark)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(
                                        isCurrentPlan
                                            ? BotanicalTheme.primary
                                            : (option.isRecommended ? BotanicalTheme.accentWarm : BotanicalTheme.primarySoft)
                                    )
                                    .clipShape(Capsule())
                            }
                            Text(option.subtitle)
                                .font(.system(size: 12))
                                .foregroundColor(BotanicalTheme.textSecondary)
                        }
                        Spacer()
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            if let realPrice = proStore.realDisplayPrice(for: option) {
                                Text(realPrice)
                                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                                    .foregroundColor(BotanicalTheme.primaryDark)
                                Text(option.periodLabel)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                            } else {
                                Text("价格加载中")
                                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                            }
                        }
                    }
                    .padding(14)
                    .background(selected ? BotanicalTheme.primarySoft.opacity(0.32) : BotanicalTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(selected ? BotanicalTheme.primary : BotanicalTheme.border, lineWidth: selected ? 2 : 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var previewToggleCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: Binding(
                get: { proStore.isPro },
                set: { newValue in
                    SensoryFeedbackService.shared.selection()
                    proStore.setPreviewProEnabled(newValue)
                    feedbackIsSuccess = newValue
                    feedbackText = proStore.statusMessage
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("测试期：一键切换 Pro 体验")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(BotanicalTheme.warmInk)
                    Text("便于未上架前真机体验全部 Pro 权益；正式提审打包时将 ENABLE_PRO_PREVIEW 设为 NO 自动隐藏")
                        .font(.system(size: 11))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .tint(BotanicalTheme.accentWarm)
        }
        .padding(14)
        .background(BotanicalTheme.warmBg)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var footerLegalSection: some View {
        VStack(spacing: 10) {
            HStack(spacing: 18) {
                Button("恢复购买") {
                    handleRestore()
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(BotanicalTheme.primary)
                .disabled(isProcessing)

                if proStore.hasStoreSubscription {
                    Button("管理订阅") {
                        SensoryFeedbackService.shared.lightTap()
                        showManageSubscriptions = true
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primary)
                }

                Button("隐私政策与用户协议") {
                    SensoryFeedbackService.shared.lightTap()
                    showLegalSheet = true
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)
            }

            Text("确认购买后将通过您的 Apple ID 账户扣款。订阅方案将在当前周期结束前 24 小时自动续费，您可随时前往 iPhone「设置 -> Apple ID -> 订阅」中管理或取消。终身买断为一次性付费，永久有效。")
                .font(.system(size: 10.5))
                .foregroundColor(BotanicalTheme.textHint)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)
        }
        .padding(.top, 2)
    }

    // MARK: - Actions

    private func handlePurchase() {
        isProcessing = true
        feedbackText = nil
        Task {
            let (ok, msg) = await proStore.purchase(productId: selectedPlanId)
            await MainActor.run {
                isProcessing = false
                feedbackIsSuccess = ok
                feedbackText = msg
                if ok {
                    SensoryFeedbackService.shared.celebrateGrand(soundEnabled: true, soundPack: .crystalBell)
                }
            }
        }
    }

    private func handleRestore() {
        isProcessing = true
        feedbackText = nil
        Task {
            let (ok, msg) = await proStore.restorePurchases()
            await MainActor.run {
                isProcessing = false
                feedbackIsSuccess = ok
                feedbackText = msg
                if ok {
                    SensoryFeedbackService.shared.lightTap()
                }
            }
        }
    }
}
