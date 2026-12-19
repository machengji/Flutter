import SwiftUI
import UIKit

/// 精装手帐收藏卡 2.0（L2 完整海报 / L3 里程碑盛典 / Replay 历史重温）
/// - 顶部手帐日付邮戳 + 印记号 `No.xxxx` + 去内卷称号
/// - 中部 5 频道微胶囊即时切换（彩虹屁 / 土味情话 / 冷笑话 / 名人名言 / 松弛签），带 3D 轻翻与触觉拨盘
/// - 底部 4 秒呼吸光环伴随自我关怀微动作 + 三段式翡翠火漆落印交响（Metal 箔金微光仅挂于 allowsHitTesting(false) 纯背景层）
/// - 深色模式下全皮肤统一采用高对比深森夜灯棉纸，彻底杜绝浅色刺眼穿透
struct CelebrationPosterView: View {
    let payload: CelebrationPayload
    var treeTargetPoint: CGPoint? = nil
    let onDismiss: () -> Void
    var onChargedDismiss: (() -> Void)? = nil
    var onFireworkBurst: (() -> Void)? = nil
    var onCloseWithOrigin: ((CGPoint) -> Void)? = nil

    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var motionService = MotionTiltService.shared

    @State private var currentQuote: String = ""
    @State private var currentSweet: String = ""
    @State private var currentJoke: String = ""
    @State private var currentFamous: FamousQuoteItem = FamousQuoteItem(
        text: "行到水穷处，坐看云起时。",
        author: "王维",
        source: "终南别业"
    )
    @State private var currentFortune: MicroFortuneSlip? = nil
    @State private var seenFortuneIds: [String] = []
    @State private var hasViewedFortuneInSession: Bool = false
    @State private var contentKind: CelebrationContentKind = .praise
    @State private var jokeRevealed: Bool = false
    @State private var cardFlipAngle: Double = 0
    @State private var inlineTip: String? = nil

    // Metal 箔金水彩晕染与完成确认状态
    @State private var stampBloomStrength: Float = 0.0
    @State private var hasStamped: Bool = false
    @State private var hasCommittedPending: Bool = false
    @State private var burstTriggerId: Int = 0
    @State private var sealBurstOrigin: CGPoint? = nil
    @State private var spotlightAscendActive: Bool = false

    // 保存与分享状态
    @State private var isSavingPoster: Bool = false
    @State private var isGeneratingAiQuote: Bool = false
    @State private var aiQuoteError: String? = nil
    @State private var isCustomAiQuoteShown: Bool = false
    @State private var sharePosterItem: SharePosterItem? = nil
    @State private var appearScale: CGFloat = 0.92
    @State private var appearOpacity: Double = 0
    @State private var dragOffsetY: CGFloat = 0
    @State private var dismissOffset: CGSize = .zero
    @State private var isClosing: Bool = false
    @State private var cardCenterInRoot: CGPoint? = nil
    @State private var birdClapPulse: Bool = false
    @State private var activeSoundTask: Task<Void, Never>? = nil
    @State private var activeCommitTask: Task<Void, Never>? = nil
    @State private var activeDismissTask: Task<Void, Never>? = nil
    @State private var activeChannelFlipTask: Task<Void, Never>? = nil
    @State private var activeTipTask: Task<Void, Never>? = nil
    @State private var isViewAlive: Bool = true
    @State private var isMotionRetained: Bool = false
    @State private var ritualOverrideText: String? = nil
    @State private var isRehearsingRitual: Bool = false
    @State private var rehearsalTipTask: Task<Void, Never>? = nil

    private static let postmarkDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 · E"
        return f
    }()

    private var isReplay: Bool { payload.tier == .replay }
    private var isMilestone: Bool { payload.tier == .l3 && (payload.milestoneTag?.isEmpty == false) }
    private var layoutStyle: CelebrationLayoutStyle { appState.celebrationLayoutStyle }
    private var isWaxStampLayout: Bool { layoutStyle == .waxStamp }

    /// 实时生效选中皮肤：固定模式下始终响应设置页最新选择，随机模式下使用本次卡面抽中的皮肤索引
    private var resolvedCardStyle: EditorialCardStyleSpec {
        let idx: Int
        if appState.isCelebrationRandomStyle {
            idx = payload.fixedCardStyleIndex ?? max(0, min(3, appState.fixedCelebrationStyleIndex))
        } else {
            idx = max(0, min(3, appState.fixedCelebrationStyleIndex))
        }
        return EditorialCardStyleSpec.allCases[idx % EditorialCardStyleSpec.allCases.count]
    }

    private var isDarkCard: Bool {
        resolvedCardStyle.isDark
    }

    /// 深色模式下若选择了浅色原画（晨光山丘 / 暖杏花环），仅轻度柔化亮度防刺眼，完整保留构图、色彩与深色字体高对比
    private var shouldSoftenLightSkinInDarkMode: Bool {
        colorScheme == .dark && !isDarkCard
    }

    private var cardBgAsset: String {
        resolvedCardStyle.bgAsset
    }

    private var cardBaseColor: Color {
        resolvedCardStyle.canvasBaseColor
    }

    private var inkPrimary: Color {
        resolvedCardStyle.inkPrimary
    }

    private var inkSecondary: Color {
        resolvedCardStyle.inkSecondary
    }

    private var cardBorderColor: Color {
        resolvedCardStyle.borderColor
    }

    /// 庆祝海报内轻胶囊（防社死场景切换 / 试演）的柔光玻璃填充
    private var surfaceGlassFill: Color {
        isDarkCard
            ? Color(hex: 0xFAF4E5).opacity(0.11)
            : Color(hex: 0x2D6A4F).opacity(0.08)
    }

    private var quoteBoxFill: Color {
        if isDarkCard {
            return Color(hex: 0x0E1B15).opacity(0.62)
        }
        return Color(hex: 0xFFFDF8).opacity(shouldSoftenLightSkinInDarkMode ? 0.78 : 0.84)
    }

    private var stampSerialText: String {
        String(format: "No.%04d", max(1, payload.totalShineNumber))
    }

    private var postmarkText: String {
        Self.postmarkDateFormatter.string(from: Date())
    }

    private var microActionText: String {
        if let override = ritualOverrideText {
            return override
        }
        if payload.isGentleWeatherCare {
            let calmPool = CelebrationRitualScene.bedtimeCalm.presetRituals
            if !calmPool.isEmpty {
                return calmPool[abs(payload.id) % calmPool.count]
            }
        }
        return appState.pickCelebrationRitual(seed: payload.id)
    }

    var body: some View {
        let baseMaskAlpha = colorScheme == .dark ? 0.76 : 0.48
        let isStatic = reduceMotion || UISnapshotLaunchConfig.isEnabled
        let liveTilt: CGSize = isStatic ? CGSize.zero : motionService.tilt
        let dragProgress = min(1.0, max(0.0, Double(dragOffsetY) / 220.0))
        let effectiveMaskAlpha = baseMaskAlpha * appearOpacity * (1.0 - dragProgress * 0.55)
        let dragScale = 1.0 - CGFloat(dragProgress) * 0.06

        ZStack {
            // 柔和遮罩（点外部安全收起：未盖章暂缓不落库，已盖章优雅凝露飞入右上角成长树）
            (colorScheme == .dark
                ? Color(hex: 0x040907).opacity(effectiveMaskAlpha)
                : Color(hex: 0x08120D).opacity(effectiveMaskAlpha)
            )
                .ignoresSafeArea()
                .onTapGesture {
                    guard !isClosing else { return }
                    SensoryFeedbackService.shared.lightTap()
                    handleCloseTap()
                }

            if !reduceMotion && !hasStamped {
                FloatingPollenMistCanvas(isDarkCard: isDarkCard)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            VStack(spacing: 12) {
                posterCardView(forExport: false)
                    .frame(maxWidth: 344)
                    .background(
                        GeometryReader { cardGeo in
                            Color.clear
                                .onAppear {
                                    let frame = cardGeo.frame(in: .global)
                                    if frame.width > 1, frame.height > 1 {
                                        cardCenterInRoot = CGPoint(x: frame.midX, y: frame.midY)
                                    }
                                }
                                .onChange(of: cardGeo.frame(in: .global)) { newFrame in
                                    if newFrame.width > 1, newFrame.height > 1 {
                                        cardCenterInRoot = CGPoint(x: newFrame.midX, y: newFrame.midY)
                                    }
                                }
                        }
                    )
                    .rotation3DEffect(.degrees(isStatic ? 0 : Double(liveTilt.height) * -5.2), axis: (x: 1, y: 0, z: 0), perspective: 0.68)
                    .rotation3DEffect(.degrees(isStatic ? 0 : Double(liveTilt.width) * 6.5), axis: (x: 0, y: 1, z: 0), perspective: 0.68)

                floatingBottomActionBar
                    .opacity(max(0.0, 1.0 - dragProgress * 1.45))
            }
            .padding(.horizontal, 16)
            .scaleEffect(reduceMotion ? 1.0 : appearScale * dragScale)
            .offset(
                x: dismissOffset.width,
                y: dismissOffset.height + dragOffsetY
            )
            .opacity(appearOpacity)
            .gesture(cardSwipeDismissGesture)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ui_snapshot_ready_celebration")
            .zIndex(10)

            if onFireworkBurst == nil && burstTriggerId > 0 && !reduceMotion {
                BotanicalPetalDewBurstLayer(
                    burstId: burstTriggerId,
                    isGrand: !payload.isGentleWeatherCare,
                    isGentleWeather: payload.isGentleWeatherCare,
                    originPoint: sealBurstOrigin
                )
                .ignoresSafeArea()
                .zIndex(20)
            }

            if spotlightAscendActive && layoutStyle == .classicSpotlight && !reduceMotion {
                SpotlightAscendOverlay(
                    prompt: microActionText,
                    startOrigin: sealBurstOrigin,
                    isDarkCard: isDarkCard
                )
                .ignoresSafeArea()
                .zIndex(25)
            }
        }
        .coordinateSpace(name: "CelebrationStageSpace")
        .onPreferenceChange(SealOriginPreferenceKey.self) { point in
            if point.x > 1, point.y > 1 {
                sealBurstOrigin = point
            }
        }
        .onAppear {
            isViewAlive = true
            if !UISnapshotLaunchConfig.isEnabled {
                SensoryFeedbackService.shared.warmUpHapticEngine()
            }
            if !isStatic && !isMotionRetained {
                isMotionRetained = true
                motionService.retain()
            }
            currentQuote = payload.quote
            currentSweet = payload.sweetQuote ?? "今天这阵微风吹得格外柔软，大概是想替我悄悄夸一句：认真照顾自己的你真的超可爱。"
            currentJoke = payload.jokeQuote ?? CelebrationLibrary.coldJokes[0]
            if let fam = payload.famousQuote {
                currentFamous = fam
            }
            let initialFortune = payload.fortuneSlip ?? CelebrationLibrary.drawFortuneSlip(totalCount: max(1, payload.stepNumberToday))
            currentFortune = initialFortune
            seenFortuneIds = [initialFortune.id]
            if payload.isGentleWeatherCare && (payload.contentKind == .joke || payload.contentKind == .sweet) {
                contentKind = .praise
            } else {
                contentKind = payload.contentKind
            }
            hasViewedFortuneInSession = (contentKind == .fortune)
            jokeRevealed = false
            if let aiText = payload.aiQuote, !aiText.isEmpty {
                currentQuote = aiText
            }

            if payload.initialStamped {
                hasStamped = true
                hasCommittedPending = true
                stampBloomStrength = 0.85
                birdClapPulse = true
                if !isReplay && !UISnapshotLaunchConfig.isEnabled {
                    if !reduceMotion {
                        if let onFireworkBurst {
                            onFireworkBurst()
                        } else {
                            burstTriggerId += 1
                        }
                    }
                    let soundOn = appState.soundEnabled
                    let pack = appState.soundPack
                    let isGentleCare = payload.isGentleWeatherCare
                    activeSoundTask?.cancel()
                    activeSoundTask = Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 50_000_000)
                        guard !Task.isCancelled else { return }
                        if isGentleCare {
                            SensoryFeedbackService.shared.celebrateGentle(soundEnabled: soundOn, soundPack: pack)
                        } else {
                            SensoryFeedbackService.shared.celebrateGrand(soundEnabled: soundOn, soundPack: pack)
                        }
                    }
                }
            }

            if reduceMotion || UISnapshotLaunchConfig.isEnabled {
                appearScale = 1.0
                appearOpacity = 1.0
            } else {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                    appearScale = 1.0
                    appearOpacity = 1.0
                }
            }
        }
        .onChange(of: payload.aiQuote) { newAiQuote in
            guard let text = newAiQuote, !text.isEmpty, contentKind == .praise else { return }
            withAnimation(.easeInOut(duration: 0.25)) {
                currentQuote = text
            }
        }
        .onDisappear {
            isViewAlive = false
            if hasStamped && !hasCommittedPending {
                commitPendingIfNeeded()
            }
            activeSoundTask?.cancel()
            activeCommitTask?.cancel()
            activeDismissTask?.cancel()
            activeChannelFlipTask?.cancel()
            activeTipTask?.cancel()
            rehearsalTipTask?.cancel()
            if isMotionRetained {
                isMotionRetained = false
                motionService.release()
            }
        }
        .sheet(item: $sharePosterItem) { item in
            CelebrationShareSheet(image: item.image)
        }
    }

    // MARK: - 精装手帐收藏卡 2.0 主体（前台与导出共享同一真相源）

    @ViewBuilder
    private func posterCardView(forExport: Bool) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                // 1. 顶部手帐日付邮戳 + 印记号 No.xxxx + 轻量频道收敛菜单（避开右上角关闭钮，留白充足）
                HStack(spacing: 6) {
                    HStack(spacing: 5) {
                        Image(systemName: "calendar")
                            .font(.system(size: 11, weight: .bold))
                        Text(postmarkText)
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(inkSecondary)
                    .padding(.horizontal, 8.5)
                    .padding(.vertical, 3.5)
                    .background(
                        Capsule()
                            .fill(isDarkCard ? Color(hex: 0xFAF4E5).opacity(0.08) : Color(hex: 0x2D6A4F).opacity(0.06))
                    )
                    .overlay(Capsule().stroke(cardBorderColor, lineWidth: 0.7))

                    Text(stampSerialText)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(isDarkCard ? Color(hex: 0xEBD29B) : Color(hex: 0x9A6B2F))
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 3.5)
                        .background(
                            Capsule()
                                .fill(isDarkCard ? Color(hex: 0xEBD29B).opacity(0.12) : Color(hex: 0xDFC28C).opacity(0.20))
                        )

                    if !forExport {
                        channelCompactMenu
                    }

                    Spacer(minLength: 0)
                }
                .padding(.top, 14)
                .padding(.trailing, forExport ? 0 : 34)
                .padding(.bottom, 10)

                // 2. L3 烫金里程碑丝带（若命中）
                if isMilestone, let label = payload.milestoneTag {
                    milestoneRibbon(label: label)
                        .padding(.bottom, 6)
                }

                // 3. 活态小圆雀共庆舞台（零分叉叶、L3 专属花环光晕与戴帽欢呼）
                mascotStageView(forExport: forExport)
                    .padding(.bottom, 6)

                stepBadgePill
                    .padding(.bottom, payload.treeStepAlreadyRecordedToday ? 5 : 8)

                if payload.treeStepAlreadyRecordedToday {
                    Text("今日关怀印记已记步 · 仍可随时抱抱自己")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(inkSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3.5)
                        .background(surfaceGlassFill)
                        .clipShape(Capsule())
                        .padding(.bottom, 7)
                }

                // 4. 完成小事标题
                Text(payload.actionTitle)
                    .font(.system(size: 19.5, weight: .heavy, design: .rounded))
                    .foregroundColor(inkPrimary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .lineLimit(2)
                    .minimumScaleFactor(0.86)
                    .padding(.horizontal, 6)

                // 5. 中部精装手帐引文框（支持 3D 轻翻与充足呼吸留白）
                contentAreaView(forExport: forExport)
                    .padding(.top, 12)
                    .rotation3DEffect(
                        .degrees(reduceMotion ? 0 : cardFlipAngle),
                        axis: (x: 0, y: 1, z: 0),
                        perspective: 0.65
                    )
            }

            Spacer().frame(height: layoutStyle == .classicFirework ? 14 : 16)

            if hasStamped && !forExport, let unlocked = appState.newlyUnlockedCollectible {
                HStack(spacing: 6) {
                    Image(systemName: "bird.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(isDarkCard ? Color(hex: 0xF5DD9E) : Color(hex: 0x2F7A59))
                    Text("顺手拾回 · 《\(unlocked.spec.name)》")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(isDarkCard ? Color(hex: 0xF5DD9E) : Color(hex: 0x1B5E42))
                        .lineLimit(1)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(isDarkCard ? Color(hex: 0xF5DD9E).opacity(0.14) : Color(hex: 0x2F7A59).opacity(0.10))
                )
                .padding(.bottom, 6)
                .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }

            if let tip = inlineTip, !forExport {
                Text(tip)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(isDarkCard ? Color(hex: 0xF2E2BC) : Color(hex: 0x1B5E42))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 6)
                    .padding(.bottom, 6)
                    .transition(.opacity)
            }

            if forExport {
                exportFooterStamp
            } else {
                interactiveRitualArea
            }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity)
        .background {
            cardBackgroundLayer(forExport: forExport)
                .allowsHitTesting(false)
        }
        .overlay(alignment: .topTrailing) {
            if !forExport {
                closeButton
                    .padding(.top, 5)
                    .padding(.trailing, 5)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .stroke(
                    hasStamped
                        ? Color(hex: 0xE2BA68).opacity(isDarkCard ? 0.72 : 0.86)
                        : cardBorderColor,
                    lineWidth: hasStamped ? 1.6 : 1.15
                )
        )
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.60 : 0.24),
            radius: 26,
            x: (forExport || reduceMotion || UISnapshotLaunchConfig.isEnabled) ? 0 : -motionService.tilt.width * 9.0,
            y: 14
        )
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - 纯背景层（Metal 箔金微光 & iOS 18 MeshGradient 严格版本守卫且永不拦截触控）

    @ViewBuilder
    private func cardBackgroundLayer(forExport: Bool) -> some View {
        let baseStack = ZStack {
            cardBaseColor

            Image(cardBgAsset)
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .brightness(shouldSoftenLightSkinInDarkMode && !forExport ? -0.07 : 0.0)
                .saturation(shouldSoftenLightSkinInDarkMode && !forExport ? 0.94 : 1.0)
                .clipped()

            if isDarkCard {
                LinearGradient(
                    colors: [
                        Color(hex: 0x0B1611).opacity(0.42),
                        Color(hex: 0x0F2019).opacity(0.28),
                        Color(hex: 0x0B1712).opacity(0.46)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            } else if shouldSoftenLightSkinInDarkMode && !forExport {
                // 深色模式下轻柔护眼微暗罩：保留浅色原画全部构图与色彩温度，防止夜间过亮刺眼
                Color(hex: 0x1A1814).opacity(0.09)
            }

            if #available(iOS 18.0, *), !forExport, !reduceMotion {
                MeshGradient(
                    width: 3,
                    height: 3,
                    points: [
                        [0.0, 0.0], [0.5, 0.0], [1.0, 0.0],
                        [0.0, 0.5], [0.5, 0.5], [1.0, 0.5],
                        [0.0, 1.0], [0.5, 1.0], [1.0, 1.0]
                    ],
                    colors: isDarkCard
                        ? [
                            Color(hex: 0x1D3D2E).opacity(0.16), Color(hex: 0x2B4A3A).opacity(0.10), Color(hex: 0x4A3A1E).opacity(0.14),
                            Color(hex: 0x162C22).opacity(0.10), Color(hex: 0xE8C882).opacity(hasStamped ? 0.14 : 0.05), Color(hex: 0x1A3327).opacity(0.10),
                            Color(hex: 0x12221B).opacity(0.12), Color(hex: 0x3D3118).opacity(hasStamped ? 0.18 : 0.08), Color(hex: 0x14261E).opacity(0.12)
                        ]
                        : [
                            Color(hex: 0xE6F2EA).opacity(0.16), Color(hex: 0xFAF3E2).opacity(0.12), Color(hex: 0xF5E1C0).opacity(0.16),
                            Color(hex: 0xF5F1E6).opacity(0.08), Color(hex: 0xE8C478).opacity(hasStamped ? 0.16 : 0.05), Color(hex: 0xECF3EC).opacity(0.10),
                            Color(hex: 0xEFE6D4).opacity(0.12), Color(hex: 0xF3D99C).opacity(hasStamped ? 0.20 : 0.08), Color(hex: 0xE6EFE8).opacity(0.12)
                        ]
                )
            }
        }

        if #available(iOS 17.0, *), !forExport, !reduceMotion, !hasStamped {
            TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: UISnapshotLaunchConfig.isEnabled)) { timeline in
                let phase = Float(timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 60.0))
                let bloom = stampBloomStrength
                let darkFlag: Float = isDarkCard ? 1.0 : 0.0
                let foilTilt: CGSize = UISnapshotLaunchConfig.isEnabled ? CGSize.zero : motionService.tilt
                baseStack.visualEffect { content, proxy in
                    content.layerEffect(
                        ShaderLibrary.waxFoilShimmer(
                            .float2(Float(proxy.size.width), Float(proxy.size.height)),
                            .float(phase),
                            .float(bloom),
                            .float(darkFlag),
                            .float2(Float(foilTilt.width), Float(foilTilt.height))
                        ),
                        maxSampleOffset: .zero
                    )
                }
            }
        } else {
            baseStack
        }
    }

    // MARK: - 活态小圆雀共庆舞台 & 轻量频道菜单

    private var availableContentKinds: [CelebrationContentKind] {
        if payload.isGentleWeatherCare {
            return CelebrationContentKind.allCases.filter { $0 != .joke && $0 != .sweet }
        }
        return CelebrationContentKind.allCases
    }

    private var channelCompactMenu: some View {
        Menu {
            ForEach(availableContentKinds) { kind in
                Button {
                    switchChannel(to: kind)
                } label: {
                    if kind == contentKind {
                        Label(kind.shortTitle, systemImage: "checkmark")
                    } else {
                        Text(kind.shortTitle)
                    }
                }
            }
        } label: {
            HStack(spacing: 3.5) {
                Text(contentKind.shortTitle)
                    .font(.system(size: 11, weight: .bold))
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
            }
            .foregroundColor(isDarkCard ? Color(hex: 0xEBD29B) : Color(hex: 0x1B5E42))
            .padding(.horizontal, 8)
            .padding(.vertical, 3.5)
            .background(
                Capsule()
                    .fill(isDarkCard ? Color(hex: 0xFAF4E5).opacity(0.10) : Color(hex: 0x2D6A4F).opacity(0.08))
            )
            .overlay(Capsule().stroke(cardBorderColor, lineWidth: 0.7))
        }
        .accessibilityLabel("切换语录频道，当前\(contentKind.shortTitle)")
    }

    private var activeBirdPerformance: CanopyBirdPerformance {
        if isMilestone {
            return .milestoneFestival
        }
        if hasStamped {
            return .cheerClap
        }
        switch contentKind {
        case .praise:
            return .welcomeWave
        case .sweet:
            return .blushGiggle
        case .joke:
            return jokeRevealed ? .blushGiggle : .jokeThinking
        case .famous:
            return .famousContemplate
        case .fortune:
            return .fortuneShake
        }
    }

    @ViewBuilder
    private func mascotStageView(forExport: Bool) -> some View {
        let perf = activeBirdPerformance
        let heroSize: CGFloat = isMilestone ? 104 : 86
        let floatTilt: CGSize = (forExport || reduceMotion || UISnapshotLaunchConfig.isEnabled) ? CGSize.zero : motionService.tilt

        ZStack {
            // 卡内立体悬空活态小圆雀（随 5 频道实时变换表演 + 轻点扑棱彩蛋 + 陀螺仪浮空视差）
            LivingCanopyBirdView(
                performance: perf,
                size: heroSize,
                isStaticExport: forExport,
                enableTickleEgg: !forExport,
                showGroundShadow: true
            )
            .scaleEffect(birdClapPulse ? 1.09 : 1.0)
            .offset(
                x: floatTilt.width * 5.8,
                y: floatTilt.height * 3.8
            )
            .simultaneousGesture(
                TapGesture().onEnded {
                    guard !forExport, hasStamped, !isClosing else { return }
                    replayBlossomBurst()
                }
            )
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.80), value: perf)
        .animation(.spring(response: 0.28, dampingFraction: 0.78), value: birdClapPulse)
    }

    // MARK: - 顶部丝带、徽章与关闭钮

    private func milestoneRibbon(label: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: "rosette")
                .font(.system(size: 11, weight: .bold))
            Text(label)
                .font(.system(size: 11, weight: .bold))
        }
        .foregroundColor(isDarkCard ? Color(hex: 0xFCE8B4) : Color(hex: 0x7A4814))
        .padding(.horizontal, 12)
        .padding(.vertical, 4.5)
        .background(
            Capsule()
                .fill(
                    isDarkCard
                        ? LinearGradient(colors: [Color(hex: 0x6A4E1F).opacity(0.92), Color(hex: 0x4A3614).opacity(0.94)], startPoint: .leading, endPoint: .trailing)
                        : LinearGradient(colors: [Color(hex: 0xFBF0D2), Color(hex: 0xF3DCA5)], startPoint: .leading, endPoint: .trailing)
                )
        )
        .overlay(
            Capsule()
                .stroke(isDarkCard ? Color(hex: 0xF5D284).opacity(0.68) : Color(hex: 0xD6A64E).opacity(0.68), lineWidth: 1)
        )
    }

    private var stepBadgePill: some View {
        HStack(spacing: 6) {
            Text(payload.badgeTitle)
            Text("·")
            Text(isReplay ? "第 \(payload.stepNumberToday) 步重温" : "今日第 \(payload.stepNumberToday) 步")
                .monospacedDigit()
        }
        .font(.system(size: 11, weight: .bold))
        .foregroundColor(inkSecondary)
        .padding(.horizontal, 11)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill(isDarkCard ? Color(hex: 0xFAF4E5).opacity(0.11) : Color(hex: 0x2D6A4F).opacity(0.08))
        )
        .overlay(
            Capsule()
                .stroke(isDarkCard ? Color(hex: 0xE8CA90).opacity(0.32) : Color(hex: 0xB8AE9A).opacity(0.55), lineWidth: 0.85)
        )
    }

    private var closeButton: some View {
        Button {
            guard !isClosing else { return }
            SensoryFeedbackService.shared.lightTap()
            handleCloseTap()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(inkSecondary)
                .frame(width: 30, height: 30)
                .background(
                    Circle()
                        .fill(isDarkCard ? Color(hex: 0x122620).opacity(0.68) : Color(hex: 0xFAF6EE).opacity(0.82))
                )
                .overlay(Circle().stroke(cardBorderColor.opacity(0.85), lineWidth: 0.8))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.92))
        .accessibilityLabel("收起庆祝卡")
        .accessibilityHint(hasStamped ? "已盖章保存，轻点或向下轻拂收进成长树" : "未盖章收起将暂缓记录，任务保持待完成")
    }

    // MARK: - 5 频道手帐引文框

    @ViewBuilder
    private func contentAreaView(forExport: Bool) -> some View {
        VStack(spacing: 8) {
            switch contentKind {
            case .praise:
                VStack(spacing: 6) {
                    if isCustomAiQuoteShown || (payload.aiQuote != nil && payload.aiQuote == currentQuote) {
                        HStack(spacing: 4) {
                            Image(systemName: "lightbulb")
                                .font(.system(size: 10, weight: .bold))
                            Text("AI 专属肯定")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .foregroundColor(isDarkCard ? Color(hex: 0xEBD29B) : Color(hex: 0x8F5632))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
                        .background(
                            Capsule()
                                .fill(isDarkCard ? Color(hex: 0xEBD29B).opacity(0.14) : Color(hex: 0xB96E4D).opacity(0.12))
                        )
                    }
                    Text("“\(currentQuote)”")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(inkPrimary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4.5)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 2)
                    if let aiErr = aiQuoteError, !forExport {
                        Text(aiErr)
                            .font(.system(size: 11))
                            .foregroundColor(BotanicalTheme.signal)
                            .multilineTextAlignment(.center)
                    }
                }

            case .sweet:
                Text(currentSweet)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(inkPrimary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4.5)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 4)

            case .joke:
                let parts = CelebrationLibrary.splitColdJoke(currentJoke)
                VStack(spacing: 8) {
                    Text(parts.setup)
                        .font(.system(size: 13.8, weight: .bold))
                        .foregroundColor(inkPrimary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(3.5)
                        .fixedSize(horizontal: false, vertical: true)

                    if let punchline = parts.punchline {
                        if jokeRevealed || forExport {
                            Divider()
                                .overlay(cardBorderColor)
                            Text(punchline)
                                .font(.system(size: 13.2, weight: .medium))
                                .foregroundColor(inkSecondary)
                                .multilineTextAlignment(.center)
                                .lineSpacing(3.5)
                                .fixedSize(horizontal: false, vertical: true)
                                .transition(.opacity)
                        } else {
                            Button {
                                SensoryFeedbackService.shared.lightTap()
                                withAnimation(reduceMotion ? .none : BotanicalMotion.pressSpring) {
                                    jokeRevealed = true
                                }
                            } label: {
                                Text("点一下揭晓笑点")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundColor(inkPrimary)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 5.5)
                                    .background(
                                        Capsule()
                                            .fill(isDarkCard ? Color(hex: 0xEBD9B0).opacity(0.18) : Color(hex: 0x2D6A4F).opacity(0.10))
                                    )
                                    .overlay(Capsule().stroke(cardBorderColor, lineWidth: 1))
                            }
                            .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                        }
                    }
                }
                .padding(.vertical, 2)

            case .famous:
                VStack(spacing: 8) {
                    Text("「\(currentFamous.text)」")
                        .font(.system(size: 15, weight: .semibold, design: .serif))
                        .foregroundColor(inkPrimary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack {
                        Spacer()
                        Text(currentFamous.attributionLine)
                            .font(.system(size: 11.5, weight: .medium, design: .serif))
                            .foregroundColor(isDarkCard ? Color(hex: 0xEBD29B) : Color(hex: 0x7A5A3A))
                    }
                }
                .padding(.vertical, 2)

            case .fortune:
                if let slip = currentFortune {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(slip.signTitle)
                                .font(.system(size: 14, weight: .heavy, design: .rounded))
                                .foregroundColor(inkPrimary)
                            Spacer()
                            Text(slip.rarity.badgeText)
                                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                                .foregroundColor(isDarkCard ? Color(hex: 0xFCE8B4) : Color(hex: 0x8C5214))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule().fill(isDarkCard ? Color(hex: 0x6A4E1F).opacity(0.65) : Color(hex: 0xF5E0B0))
                                )
                        }
                        if !slip.summary.isEmpty {
                            Text(slip.summary)
                                .font(.system(size: 12.5))
                                .foregroundColor(inkSecondary)
                                .lineSpacing(3)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("宜 · \(slip.yiText)")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(isDarkCard ? Color(hex: 0x9BE3BF) : Color(hex: 0x1B5E42))
                            Text("忌 · \(slip.jiText)")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(isDarkCard ? Color(hex: 0xF0B984) : Color(hex: 0x9A5226))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, minHeight: 92)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(quoteBoxFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(cardBorderColor, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onTapGesture {
            guard !forExport else { return }
            if contentKind == .joke && !jokeRevealed {
                SensoryFeedbackService.shared.lightTap()
                withAnimation(reduceMotion ? .none : BotanicalMotion.pressSpring) {
                    jokeRevealed = true
                }
                return
            }
            SensoryFeedbackService.shared.lightTap()
            drawNextContent()
        }
    }

    // MARK: - 底部纯粹庆祝确认区（极简克制高定按钮：零环圈、零光圈、零光线、零小鸟，点击 0ms 瞬发烟花）

    @ViewBuilder
    private var interactiveRitualArea: some View {
        VStack(spacing: 12) {
            breathRitualRow
            celebrationConfirmButton
        }
    }

    @ViewBuilder
    private var breathRitualRow: some View {
        if !microActionText.isEmpty {
            VStack(spacing: 6) {
                Text(microActionText)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(inkPrimary.opacity(0.92))
                    .multilineTextAlignment(.center)
                    .lineSpacing(2.5)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 8)
                    .scaleEffect(isRehearsingRitual ? 1.04 : 1.0)
                    .animation(.spring(response: 0.25, dampingFraction: 0.78), value: isRehearsingRitual)

                if isRehearsingRitual {
                    Text("试演中 · 照着上面那 1 秒微动作做一次，让大脑记住这一刻")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(inkPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(surfaceGlassFill)
                        .clipShape(Capsule())
                        .transition(.opacity.combined(with: .scale(scale: 0.94)))
                }

                if !hasStamped {
                    breathRitualControlBar
                }
            }
            .opacity(spotlightAscendActive ? 0.0 : 1.0)
        }
    }

    private var breathRitualControlBar: some View {
        let isDiscrete = appState.celebrationRitualScene == .publicDiscrete
        let sceneIcon = isDiscrete ? "speaker.slash.fill" : "sun.max.fill"
        let sceneLabel = isDiscrete ? "已开防社死静音" : "公开场合切静音"

        return HStack(spacing: 8) {
            if payload.isGentleWeatherCare {
                HStack(spacing: 4) {
                    Image(systemName: "moon.stars.fill")
                        .font(.system(size: 9.5, weight: .bold))
                    Text("睡前静心舒缓")
                        .font(.system(size: 10.5, weight: .semibold))
                }
                .foregroundColor(inkSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(surfaceGlassFill)
                .clipShape(Capsule())
            } else {
                Button {
                    SensoryFeedbackService.shared.selection()
                    let nextScene: CelebrationRitualScene = isDiscrete ? .all : .publicDiscrete
                    withAnimation(.easeInOut(duration: 0.2)) {
                        appState.setCelebrationRitualScene(nextScene)
                        ritualOverrideText = appState.pickCelebrationRitual(seed: payload.id + (nextScene == .publicDiscrete ? 7 : 0))
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: sceneIcon)
                            .font(.system(size: 9.5, weight: .bold))
                        Text(sceneLabel)
                            .font(.system(size: 10.5, weight: .semibold))
                    }
                    .foregroundColor(inkSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(surfaceGlassFill)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }

            Button {
                triggerPosterRitualRehearsal()
            } label: {
                Text(isRehearsingRitual ? "试演完成" : "试演一下")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(inkSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(surfaceGlassFill)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    private func triggerPosterRitualRehearsal() {
        SensoryFeedbackService.shared.microStepComplete()
        appState.previewCelebrationRitual(microActionText)
        withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
            isRehearsingRitual = true
        }
        rehearsalTipTask?.cancel()
        rehearsalTipTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) {
                isRehearsingRitual = false
            }
        }
    }

    private var celebrationConfirmButton: some View {
        let gradientColors: [Color] = {
            if isDarkCard {
                return [Color(hex: 0xF5DD9E), Color(hex: 0xD8AA54)]
            }
            return resolvedCardStyle == .blossomWreath
                ? [Color(hex: 0xC97A58), Color(hex: 0xA4573A)]
                : [Color(hex: 0x347E5D), Color(hex: 0x205C42)]
        }()

        let fgColor: Color = isDarkCard ? Color(hex: 0x162C22) : Color(hex: 0xFFFDF8)

        let shadowColor: Color = isDarkCard
            ? Color.black.opacity(0.34)
            : gradientColors[1].opacity(0.30)

        return Group {
            if hasStamped {
                Text(stampedQuietFootline)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(inkSecondary.opacity(0.78))
                    .multilineTextAlignment(.center)
                    .padding(.top, 2)
                    .padding(.bottom, 2)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            } else {
                PureSealHoldButton(
                    idleLabel: isReplay ? "按住重温" : "按住盖章",
                    chargingLabel: "共振中",
                    completedLabel: isReplay ? "已重温" : "已盖章",
                    isStamped: hasStamped,
                    topColor: gradientColors[0],
                    bottomColor: gradientColors[1],
                    inkColor: fgColor,
                    highlightColor: isDarkCard && !hasStamped ? Color(hex: 0x162C22) : .white,
                    shadowColor: shadowColor,
                    onCharged: {
                        triggerInstantCelebrationComplete()
                    },
                    onShortPressHint: {
                        showInlineTip("按住小圆章片刻即可盖章绽放")
                    }
                )
                .transition(.scale(scale: 0.76).combined(with: .opacity))
            }
        }
        .padding(.vertical, 2)
    }

    private var stampedQuietFootline: String {
        if isReplay {
            return "已重温这一刻 · 向下轻拂或点空白收起"
        }
        if payload.treeStepAlreadyRecordedToday {
            return "随时可回来抱抱自己 · 轻拂或点空白收起"
        }
        return "已完成 · 向下轻拂或点空白收进成长树"
    }

    private func replayBlossomBurst() {
        if !payload.isGentleWeatherCare {
            SensoryFeedbackService.shared.microStepComplete()
        }
        birdClapPulse.toggle()
        if let onFireworkBurst {
            onFireworkBurst()
        } else {
            burstTriggerId += 1
        }
        if payload.isGentleWeatherCare {
            SensoryFeedbackService.shared.celebrateGentle(
                soundEnabled: appState.soundEnabled,
                soundPack: appState.soundPack
            )
        } else {
            SensoryFeedbackService.shared.celebrateGrand(
                soundEnabled: appState.soundEnabled,
                soundPack: appState.soundPack
            )
        }
    }

    private func triggerInstantCelebrationComplete() {
        guard !hasStamped else { return }

        // 0ms 瞬发：先更新完成态、暂停背景 Shader 释放 GPU，立刻绽放顶层水彩鲜花与轻触觉
        withAnimation(reduceMotion ? .none : .spring(response: 0.30, dampingFraction: 0.82)) {
            hasStamped = true
        }
        stampBloomStrength = 1.0
        birdClapPulse = true

        if let onFireworkBurst {
            onFireworkBurst()
        } else {
            burstTriggerId += 1
        }

        if layoutStyle == .classicSpotlight && !reduceMotion && !payload.isGentleWeatherCare {
            spotlightAscendActive = true
        }
        if !payload.isGentleWeatherCare {
            SensoryFeedbackService.shared.microStepComplete()
        }

        let fortuneToCollect = (!isReplay && (contentKind == .fortune || hasViewedFortuneInSession)) ? currentFortune?.id : nil
        let soundOn = appState.soundEnabled
        let pack = appState.soundPack
        let isGentleCare = payload.isGentleWeatherCare

        // 0.05s 补播预热和弦音效（不阻塞花雨第 0 帧渲染；柔光关怀强制低刺激节奏）
        activeSoundTask?.cancel()
        activeSoundTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 50_000_000)
            guard !Task.isCancelled else { return }
            if isGentleCare {
                SensoryFeedbackService.shared.celebrateGentle(soundEnabled: soundOn, soundPack: pack)
            } else {
                SensoryFeedbackService.shared.celebrateGrand(soundEnabled: soundOn, soundPack: pack)
            }
        }

        // 0.12s 落库确认（后台串行队列异步写盘，主线程零卡顿；提前关闭会在 handleCloseTap/onDisappear 幂等补提交）
        activeCommitTask?.cancel()
        activeCommitTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard !Task.isCancelled else { return }
            commitPendingIfNeeded(collectedFortuneId: fortuneToCollect)
        }

        // 盖完章安静停留，由用户点空白蒙层、点右上 X 或向下轻拂优雅收进成长树
        activeDismissTask?.cancel()
        activeDismissTask = nil
    }

    private var exportFooterStamp: some View {
        HStack(spacing: 8) {
            ArtisanWaxSealView(
                diameter: 42,
                birdAsset: "CanopyBirdStamp",
                birdScale: 0.72,
                rotationDegrees: -6,
                isStaticExport: true
            )
            VStack(alignment: .leading, spacing: 2) {
                Text("微步 · 温柔印记 \(stampSerialText)")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(inkPrimary)
                Text(microActionText)
                    .font(.system(size: 10.5))
                    .foregroundColor(inkSecondary)
                    .lineLimit(1)
            }
            Spacer()
        }
        .padding(.top, 8)
    }

    /// 卡片下方暗幕区极轻无框工具栏（纯雾白轻字 + 44pt 隐形舒适热区，零遮挡手帐水彩底画）
    private var floatingBottomActionBar: some View {
        let showAiCustom = contentKind == .praise && appState.isAiApiConfigured && !payload.isGentleWeatherCare
        let barInk = Color(hex: 0xF7F3EA).opacity(0.86)
        let dividerInk = Color(hex: 0xF7F3EA).opacity(0.24)

        return HStack(spacing: 0) {
            Button {
                guard !isClosing else { return }
                SensoryFeedbackService.shared.lightTap()
                aiQuoteError = nil
                isCustomAiQuoteShown = false
                drawNextContent()
            } label: {
                Label("换一句", systemImage: "arrow.triangle.2.circlepath")
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))

            if showAiCustom {
                Rectangle()
                    .fill(dividerInk)
                    .frame(width: 0.6, height: 11)

                Button {
                    guard !isClosing else { return }
                    SensoryFeedbackService.shared.lightTap()
                    triggerOnDemandAiPraise()
                } label: {
                    Label(isGeneratingAiQuote ? "生成中" : "AI 定制", systemImage: "lightbulb")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .disabled(isGeneratingAiQuote)
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
            }

            Rectangle()
                .fill(dividerInk)
                .frame(width: 0.6, height: 11)

            Button {
                guard !isClosing else { return }
                SensoryFeedbackService.shared.lightTap()
                savePosterToAlbum()
            } label: {
                Label(isSavingPoster ? "保存中" : "存海报", systemImage: "arrow.down.circle")
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .disabled(isSavingPoster)
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))

            Rectangle()
                .fill(dividerInk)
                .frame(width: 0.6, height: 11)

            Button {
                guard !isClosing else { return }
                SensoryFeedbackService.shared.lightTap()
                prepareSharePoster()
            } label: {
                Label("分享", systemImage: "paperplane")
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
        }
        .foregroundColor(barInk)
        .shadow(color: Color.black.opacity(0.32), radius: 6, y: 2)
    }

    /// 向下轻拂跟手收起手势（仅响应向下滑，超过阈值即轻盈收进成长树）
    private var cardSwipeDismissGesture: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .local)
            .onChanged { value in
                guard !isClosing else { return }
                let dy = value.translation.height
                let dx = abs(value.translation.width)
                guard dy > 0, dy > dx * 0.75 else { return }
                dragOffsetY = dy * 0.78
            }
            .onEnded { value in
                guard !isClosing else { return }
                let dy = value.translation.height
                let predictedDy = value.predictedEndTranslation.height
                if dy > 78 || predictedDy > 150 {
                    SensoryFeedbackService.shared.lightTap()
                    handleCloseTap()
                } else {
                    withAnimation(reduceMotion ? .none : .spring(response: 0.34, dampingFraction: 0.82)) {
                        dragOffsetY = 0
                    }
                }
            }
    }

    // MARK: - 交互逻辑

    private func triggerOnDemandAiPraise() {
        guard !isGeneratingAiQuote else { return }
        isGeneratingAiQuote = true
        aiQuoteError = nil
        let targetTitle = payload.actionTitle
        Task {
            do {
                let text = try await appState.requestOnDemandAiPraise(actionTitle: targetTitle)
                await MainActor.run {
                    isGeneratingAiQuote = false
                    currentQuote = text
                    isCustomAiQuoteShown = true
                    SensoryFeedbackService.shared.microStepComplete()
                }
            } catch {
                await MainActor.run {
                    isGeneratingAiQuote = false
                    let msg = "AI 定制失败：\(error.localizedDescription)"
                    aiQuoteError = msg
                    showInlineTip(msg)
                }
            }
        }
    }

    private func switchChannel(to target: CelebrationContentKind) {
        if payload.isGentleWeatherCare && (target == .joke || target == .sweet) {
            return
        }
        guard target != contentKind else {
            SensoryFeedbackService.shared.lightTap()
            drawNextContent()
            return
        }
        SensoryFeedbackService.shared.selection()
        jokeRevealed = false
        activeChannelFlipTask?.cancel()
        if reduceMotion {
            contentKind = target
            return
        }
        withAnimation(.easeIn(duration: 0.12)) {
            cardFlipAngle = 6.5
        }
        activeChannelFlipTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 110_000_000)
            guard !Task.isCancelled, isViewAlive else { return }
            contentKind = target
            if target == .fortune {
                hasViewedFortuneInSession = true
            }
            withAnimation(.spring(response: 0.30, dampingFraction: 0.78)) {
                cardFlipAngle = 0
            }
        }
    }

    private func commitPendingIfNeeded(collectedFortuneId: String? = nil) {
        guard !hasCommittedPending else { return }
        hasCommittedPending = true
        let resolvedFortune = collectedFortuneId ?? ((!isReplay && (contentKind == .fortune || hasViewedFortuneInSession)) ? currentFortune?.id : nil)
        appState.confirmPendingCelebration(collectedFortuneId: resolvedFortune)
    }

    private func handleCloseTap() {
        guard !isClosing else { return }
        isClosing = true

        let stamped = hasStamped
        if stamped {
            if !hasCommittedPending {
                commitPendingIfNeeded()
            } else if !isReplay && (contentKind == .fortune || hasViewedFortuneInSession),
                      let fortuneId = currentFortune?.id {
                appState.confirmPendingCelebration(collectedFortuneId: fortuneId)
            }
        }
        activeDismissTask?.cancel()
        activeDismissTask = nil

        if reduceMotion || UISnapshotLaunchConfig.isEnabled {
            invokeCloseCallback(isStamped: stamped)
            return
        }

        // 先执行 0.20s 优雅缩收微扬退场，并在 0.14s 处衔接外层流光花露升空，杜绝卡片硬切消失
        withAnimation(.easeInOut(duration: 0.20)) {
            appearScale = stamped ? 0.84 : 0.92
            dismissOffset = stamped ? CGSize(width: 18, height: -26) : CGSize(width: 0, height: 18)
            appearOpacity = 0
        }

        let delayNs: UInt64 = stamped ? 140_000_000 : 160_000_000
        activeDismissTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: delayNs)
            guard !Task.isCancelled else { return }
            invokeCloseCallback(isStamped: stamped)
        }
    }

    private func invokeCloseCallback(isStamped: Bool) {
        if isStamped {
            if let onCloseWithOrigin, let origin = cardCenterInRoot {
                let adjustedOrigin = CGPoint(x: origin.x, y: origin.y + dragOffsetY * 0.5)
                onCloseWithOrigin(adjustedOrigin)
            } else if let onChargedDismiss {
                onChargedDismiss()
            } else {
                onDismiss()
            }
        } else {
            onDismiss()
        }
    }

    private static let gentleWeatherCalmQuotes: [String] = [
        "心情起雾或下雨的时候，不需要勉强自己立刻放晴，先安心接住现在的自己就好。",
        "能停下来照顾有点低落或疲惫的自己，本身就是非常温柔且诚实的勇气。",
        "乌云挡住太阳只是天气在换气，今天不用完成什么任务，先让自己舒服地待一会儿。",
        "哪怕今天只是安静地呼吸、喝一口温水，你依然稳稳地陪在自己身边。"
    ]

    private func drawNextGentleWeatherFortune() -> MicroFortuneSlip {
        let rainWinterIds: Set<String> = ["f-5", "f-11", "f-19"]
        let rainWinterPool = CelebrationLibrary.fortuneSlips.filter {
            $0.season == "冬藏卷" || rainWinterIds.contains($0.id)
        }
        let fresh = rainWinterPool.filter { !seenFortuneIds.contains($0.id) }
        let pool = fresh.isEmpty ? rainWinterPool : fresh
        return pool.randomElement() ?? CelebrationLibrary.fortuneSlips[0]
    }

    private func drawNextContent() {
        jokeRevealed = false
        Task { @MainActor in
            switch contentKind {
            case .praise:
                let next: String
                if payload.isGentleWeatherCare {
                    let candidates = Self.gentleWeatherCalmQuotes.filter { $0 != currentQuote }
                    next = candidates.randomElement() ?? Self.gentleWeatherCalmQuotes[0]
                } else {
                    next = await appState.pickNextPraiseQuote(for: payload.actionTitle)
                }
                withAnimation(reduceMotion ? .none : .easeInOut(duration: 0.18)) {
                    currentQuote = next
                }
            case .sweet:
                let next = await appState.pickNextSweetQuote()
                withAnimation(reduceMotion ? .none : .easeInOut(duration: 0.18)) {
                    currentSweet = next
                }
            case .joke:
                let next = await appState.pickNextColdJokeQuote()
                withAnimation(reduceMotion ? .none : .easeInOut(duration: 0.18)) {
                    currentJoke = next
                }
            case .famous:
                let next = await appState.pickNextFamousQuote()
                withAnimation(reduceMotion ? .none : .easeInOut(duration: 0.18)) {
                    currentFamous = next
                }
            case .fortune:
                let next: MicroFortuneSlip
                if payload.isGentleWeatherCare {
                    next = drawNextGentleWeatherFortune()
                } else {
                    next = CelebrationLibrary.drawFortuneSlip(
                        totalCount: max(1, payload.stepNumberToday + seenFortuneIds.count),
                        recentIds: seenFortuneIds
                    )
                }
                seenFortuneIds.append(next.id)
                if seenFortuneIds.count > 8 {
                    seenFortuneIds = Array(seenFortuneIds.suffix(8))
                }
                withAnimation(reduceMotion ? .none : .easeInOut(duration: 0.18)) {
                    currentFortune = next
                }
            }
        }
    }

    private func showInlineTip(_ text: String, duration: TimeInterval = 2.4) {
        activeTipTask?.cancel()
        withAnimation(.easeInOut(duration: 0.2)) {
            inlineTip = text
        }
        let durationNs = UInt64(max(0.5, duration) * 1_000_000_000)
        activeTipTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: durationNs)
            guard !Task.isCancelled, isViewAlive, inlineTip == text else { return }
            withAnimation(.easeOut(duration: 0.2)) {
                inlineTip = nil
            }
        }
    }

    @MainActor
    private func renderExportPosterImage() -> UIImage? {
        let exportView = posterCardView(forExport: true)
            .frame(width: 360)
            .padding(20)
            .background(cardBaseColor)
            .environment(\.colorScheme, colorScheme)
            .environmentObject(appState)
        let renderer = ImageRenderer(content: exportView)
        renderer.scale = UIScreen.main.scale
        return renderer.uiImage
    }

    private func savePosterToAlbum() {
        guard !isSavingPoster else { return }
        isSavingPoster = true
        guard let image = renderExportPosterImage() else {
            isSavingPoster = false
            showInlineTip("海报生成失败，请重试")
            return
        }
        PhotoAlbumSaveBridge.save(image: image) { error in
            Task { @MainActor in
                isSavingPoster = false
                if let error {
                    showInlineTip("保存未成功：请在系统设置允许相册写入（\(error.localizedDescription)）", duration: 4.0)
                } else {
                    showInlineTip("精装手帐海报已保存至系统相册")
                }
            }
        }
    }

    private func prepareSharePoster() {
        if let image = renderExportPosterImage() {
            sharePosterItem = SharePosterItem(image: image)
        } else {
            showInlineTip("海报准备失败，请重试")
        }
    }
}

/// 4 套 1B+ 莫兰迪庆祝卡视觉配置
private enum EditorialCardStyleSpec: Int, CaseIterable {
    case morningSprout = 0
    case starryNight = 1
    case blossomWreath = 2
    case classicAstro = 3

    var bgAsset: String {
        switch self {
        case .morningSprout: return "CanopyCardMorningHills"
        case .starryNight: return "CanopyCardMoonlitPines"
        case .blossomWreath: return "CanopyCardApricotWreath"
        case .classicAstro: return "CanopyCardSunlitValley"
        }
    }

    var isDark: Bool {
        self == .starryNight || self == .classicAstro
    }

    var canvasBaseColor: Color {
        switch self {
        case .morningSprout: return Color(hex: 0xF3F7F2)
        case .starryNight: return Color(hex: 0x162A24)
        case .blossomWreath: return Color(hex: 0xFDF7F1)
        case .classicAstro: return Color(hex: 0x0F4643)
        }
    }

    var inkPrimary: Color {
        switch self {
        case .morningSprout: return Color(hex: 0x1D3F30)
        case .starryNight: return Color(hex: 0xF7F3E6)
        case .blossomWreath: return Color(hex: 0x462E24)
        case .classicAstro: return Color(hex: 0xFAF4E5)
        }
    }

    var inkSecondary: Color {
        switch self {
        case .morningSprout: return Color(hex: 0x4F6B5D)
        case .starryNight: return Color(hex: 0xD9C9A3)
        case .blossomWreath: return Color(hex: 0x7A5B4C)
        case .classicAstro: return Color(hex: 0xE7C98F)
        }
    }

    var borderColor: Color {
        switch self {
        case .morningSprout: return Color(hex: 0xDEE7DE)
        case .starryNight: return Color(hex: 0xDAC89C).opacity(0.36)
        case .blossomWreath: return Color(hex: 0xEAD6C9)
        case .classicAstro: return Color(hex: 0xE8CA90).opacity(0.40)
        }
    }

    var buttonAccent: Color {
        switch self {
        case .morningSprout: return Color(hex: 0xDAEBE0)
        case .starryNight: return Color(hex: 0xEBD9B0)
        case .blossomWreath: return Color(hex: 0xF4DDD2)
        case .classicAstro: return Color(hex: 0xF3DDB2)
        }
    }

    var buttonSecondaryAccent: Color {
        switch self {
        case .morningSprout: return Color(hex: 0xC5DFCF)
        case .starryNight: return Color(hex: 0xD8BF89)
        case .blossomWreath: return Color(hex: 0xEAC9BA)
        case .classicAstro: return Color(hex: 0xDFC082)
        }
    }

    var buttonBorder: Color {
        switch self {
        case .morningSprout: return Color(hex: 0x9BC2AA).opacity(0.82)
        case .starryNight: return Color(hex: 0xF2E2BC).opacity(0.82)
        case .blossomWreath: return Color(hex: 0xDEB29E).opacity(0.82)
        case .classicAstro: return Color(hex: 0xF8E9C6).opacity(0.84)
        }
    }

    var buttonTextColor: Color {
        switch self {
        case .morningSprout: return Color(hex: 0x1D3F30)
        case .starryNight: return Color(hex: 0x162A24)
        case .blossomWreath: return Color(hex: 0x462E24)
        case .classicAstro: return Color(hex: 0x0E3D3B)
        }
    }
}

private struct SealOriginPreferenceKey: PreferenceKey {
    static let defaultValue: CGPoint = .zero
    static func reduce(value: inout CGPoint, nextValue: () -> CGPoint) {
        let next = nextValue()
        if next.x > 1, next.y > 1 {
            value = next
        }
    }
}

/// 森系花信版专属：满格瞬间庆祝微动作从印章位柔和放大升至舞台中央，与烟花气泡共舞
private struct SpotlightAscendOverlay: View {
    let prompt: String
    let startOrigin: CGPoint?
    let isDarkCard: Bool

    @State private var ascended: Bool = false
    @State private var vanished: Bool = false

    var body: some View {
        GeometryReader { geo in
            let from = (startOrigin != nil && (startOrigin?.x ?? 0) > 1)
                ? (startOrigin ?? CGPoint(x: geo.size.width * 0.5, y: geo.size.height * 0.70))
                : CGPoint(x: geo.size.width * 0.5, y: geo.size.height * 0.70)
            let target = CGPoint(x: geo.size.width * 0.5, y: geo.size.height * 0.45)
            let curPos = ascended ? target : from

            if !prompt.isEmpty {
                Text(prompt)
                    .font(.system(size: 16.5, weight: .bold, design: .rounded))
                    .foregroundColor(isDarkCard ? Color(hex: 0xFFF7E4) : Color(hex: 0x1D3F30))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(
                        Capsule()
                            .fill((isDarkCard ? Color(hex: 0x12261E) : Color(hex: 0xFFFDF8)).opacity(0.90))
                            .overlay(
                                Capsule()
                                    .stroke(Color(hex: 0xE2BA68).opacity(0.75), lineWidth: 1.2)
                            )
                            .shadow(color: Color(hex: 0xF3D48B).opacity(0.38), radius: 14)
                    )
                    .frame(maxWidth: min(geo.size.width * 0.84, 320))
                    .scaleEffect(ascended ? 1.14 : 0.82)
                    .position(curPos)
                    .opacity(vanished ? 0 : 1)
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(.spring(response: 0.46, dampingFraction: 0.76)) {
                ascended = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.88) {
                withAnimation(.easeOut(duration: 0.25)) {
                    vanished = true
                }
            }
        }
    }
}

/// 轻柔漂浮花粉微尘背景（纯圆润柔光微尘，零星芒）
private struct FloatingPollenMistCanvas: View {
    let isDarkCard: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: UISnapshotLaunchConfig.isEnabled)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let baseColor = isDarkCard ? Color(hex: 0xF2E2BC) : Color(hex: 0xD6E8DA)
                for i in 0..<18 {
                    let seed = Double(i) * 1.73
                    let x = (sin(t * 0.14 + seed * 2.1) * 0.5 + 0.5) * size.width
                    let y = (fmod(seed * 0.29 + t * 0.015, 1.0)) * size.height
                    let r = CGFloat(2.0 + Double(i % 3) * 1.2)
                    let alpha = 0.10 + 0.12 * (sin(t * 0.8 + seed) * 0.5 + 0.5)
                    ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(baseColor.opacity(alpha)))
                }
            }
        }
    }
}

private struct SharePosterItem: Identifiable {
    let id = UUID()
    let image: UIImage
}

private struct CelebrationShareSheet: UIViewControllerRepresentable {
    let image: UIImage

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [image], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// 真实相册写入结果回调桥接（严禁忽略权限错误假报保存成功）
final class PhotoAlbumSaveBridge: NSObject {
    private static let lock = NSLock()
    private static var activeBridges: [ObjectIdentifier: PhotoAlbumSaveBridge] = [:]
    private let completion: (Error?) -> Void

    private init(completion: @escaping (Error?) -> Void) {
        self.completion = completion
    }

    static func save(image: UIImage, completion: @escaping (Error?) -> Void) {
        let bridge = PhotoAlbumSaveBridge(completion: completion)
        let key = ObjectIdentifier(bridge)
        lock.lock()
        activeBridges[key] = bridge
        lock.unlock()
        UIImageWriteToSavedPhotosAlbum(
            image,
            bridge,
            #selector(handleSave(_:didFinishSavingWithError:contextInfo:)),
            nil
        )
    }

    @objc private func handleSave(
        _ image: UIImage,
        didFinishSavingWithError error: Error?,
        contextInfo: UnsafeRawPointer?
    ) {
        let key = ObjectIdentifier(self)
        Self.lock.lock()
        Self.activeBridges.removeValue(forKey: key)
        Self.lock.unlock()
        completion(error)
    }
}
