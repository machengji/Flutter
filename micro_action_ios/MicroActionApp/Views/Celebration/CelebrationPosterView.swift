import SwiftUI
import UIKit

/// 破框精灵立体弹窗庆祝卡（非全屏居中悬浮弹窗，顶部小新芽精灵物理破框探出，文字与水彩画布无缝融合）
struct CelebrationPosterView: View {
    let payload: CelebrationPayload
    var treeTargetPoint: CGPoint? = nil
    let onDismiss: () -> Void
    var onChargedDismiss: (() -> Void)? = nil
    var onFireworkBurst: (() -> Void)? = nil

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService

    @State private var currentQuote: String = ""
    @State private var currentJoke: String = ""
    @State private var currentAiQuote: String = ""
    @State private var isAiLoading: Bool = false
    @State private var isSavingPoster: Bool = false
    @State private var isPreparingShare: Bool = false
    @State private var inlineTip: String? = nil

    // 单焦点互动状态
    @State private var spotlightMode: SpotlightMode = .praise
    @State private var isJokeRevealed: Bool = false
    @State private var isSwitchingSpotlight: Bool = false
    @State private var sharePosterItem: SharePosterItem? = nil

    // 幸运签状态
    @State private var currentFortune: MicroFortuneSlip? = nil

    // 分层入场与呼吸动效状态
    @State private var appearScale: CGFloat = 0.86
    @State private var appearOpacity: Double = 0
    @State private var mascotScale: CGFloat = 0.65
    @State private var mascotEnterY: CGFloat = 24
    @State private var mascotBreathing: Bool = false
    @State private var contentOpacity: Double = 0
    @State private var contentOffsetY: CGFloat = 12
    @State private var isChargingGlow: Bool = false
    @State private var chargeProgress: Double = 0
    @State private var innerBurstId: Int = 1
    @State private var hasCompletedCharge: Bool = false
    @State private var isFinaleStage: Bool = false
    @State private var isFadingOutFinale: Bool = false
    @State private var ritualSlotMidY: CGFloat? = nil

    private var theme: CelebrationThemeSkin {
        appState.themeSkin
    }

    private enum CelebrationCardStyle: Int, CaseIterable {
        case morningSprout = 0   // 破框小芽晨光卡
        case starryNight = 1     // 星空许愿夜光卡
        case blossomWreath = 2   // 水彩花环奖章卡
        case classicAstro = 3    // 经典欢呼卡通卡（阿童木飞天挥拳 + 旋转放射星芒）

        var backgroundImage: String {
            switch self {
            case .morningSprout: return "IllustCelebrationPoster"
            case .starryNight: return "IllustCelebrationStarry"
            case .blossomWreath: return "IllustCelebrationBlossom"
            case .classicAstro: return "IllustCelebrationClassic"
            }
        }

        var canvasBaseColor: Color {
            switch self {
            case .morningSprout: return Color(hex: 0xFAF6ED)
            case .starryNight: return Color(hex: 0x1A3630)
            case .blossomWreath: return Color(hex: 0xFDF8F2)
            case .classicAstro: return Color(hex: 0x006766)
            }
        }

        var inkPrimary: Color {
            switch self {
            case .morningSprout: return Color(hex: 0x1D4231)
            case .starryNight: return Color(hex: 0xFBF6E8)
            case .blossomWreath: return Color(hex: 0x4A2B20)
            case .classicAstro: return Color(hex: 0xFDF6E7)
            }
        }

        var inkSecondary: Color {
            switch self {
            case .morningSprout: return Color(hex: 0x4C6B5B)
            case .starryNight: return Color(hex: 0xE6D7B3)
            case .blossomWreath: return Color(hex: 0x7E5747)
            case .classicAstro: return Color(hex: 0xF5D28C)
            }
        }

        var borderColor: Color {
            switch self {
            case .morningSprout: return Color(hex: 0xEFE6D3)
            case .starryNight: return Color(hex: 0xD9C496).opacity(0.42)
            case .blossomWreath: return Color(hex: 0xECD6C8)
            case .classicAstro: return Color(hex: 0xF5D28C).opacity(0.46)
            }
        }

        var buttonAccent: Color {
            switch self {
            case .morningSprout: return Color(hex: 0xD7EBDC)
            case .starryNight: return Color(hex: 0xF3E2BA)
            case .blossomWreath: return Color(hex: 0xF7DDD2)
            case .classicAstro: return Color(hex: 0xF9E4B7)
            }
        }

        var buttonSecondaryAccent: Color {
            switch self {
            case .morningSprout: return Color(hex: 0xC1DFC9)
            case .starryNight: return Color(hex: 0xE5CD96)
            case .blossomWreath: return Color(hex: 0xEFC8B7)
            case .classicAstro: return Color(hex: 0xEBC57A)
            }
        }

        var buttonBorder: Color {
            switch self {
            case .morningSprout: return Color(hex: 0xA8CEB2).opacity(0.78)
            case .starryNight: return Color(hex: 0xF5E7C6).opacity(0.85)
            case .blossomWreath: return Color(hex: 0xE4B29D).opacity(0.82)
            case .classicAstro: return Color(hex: 0xFFF2D4).opacity(0.88)
            }
        }

        var buttonTextColor: Color {
            switch self {
            case .morningSprout: return Color(hex: 0x1D4432)
            case .starryNight: return Color(hex: 0x193630)
            case .blossomWreath: return Color(hex: 0x4A2B20)
            case .classicAstro: return Color(hex: 0x005251)
            }
        }
    }

    private var cardStyle: CelebrationCardStyle {
        let styles = CelebrationCardStyle.allCases
        if !appState.isCelebrationRandomStyle,
           let fixed = CelebrationCardStyle(rawValue: appState.fixedCelebrationStyleIndex) {
            return fixed
        }
        return styles[abs(payload.id) % styles.count]
    }

    private var socialPersonaTitle: String {
        CelebrationLibrary.computeSocialPersona(
            todayCount: appState.todayShineCount,
            totalCount: appState.shineRecords.count
        )
    }

    private var currentTreeSpeciesName: String {
        let idx = appState.shineRecords.isEmpty ? 0 : (max(0, appState.shineRecords.count - 1) / ForestTreeSpecies.stepsPerTree)
        return ForestTreeSpecies.forIndex(idx).displayName
    }

    private var layoutStyle: CelebrationLayoutStyle {
        appState.celebrationLayoutStyle
    }

    private var ritualPrompt: String {
        appState.pickCelebrationRitual(seed: payload.id)
    }

    /// 预览阶段展示即将达成的步数，印章确认落库后平滑保持同一数字不跳变
    private var displayedStepNumber: Int {
        appState.todayShineCount + (appState.hasPendingCelebrationCommit ? 1 : 0)
    }

    var body: some View {
        ZStack {
            // 长按完成瞬间黑底柔和散开透出下方主界面与顶部树苗，飞入收拢阶段彻底透明
            Color.black.opacity(isFadingOutFinale ? 0.0 : (isFinaleStage ? 0.12 : 0.42))
                .ignoresSafeArea()
                .animation(.easeInOut(duration: isFadingOutFinale ? 0.36 : 0.34), value: isFinaleStage)
                .animation(.easeInOut(duration: 0.36), value: isFadingOutFinale)
                .onTapGesture {
                    guard !isFinaleStage else { return }
                    dismissWithCopy()
                }

            GeometryReader { geo in
                let isClassic = (cardStyle == .classicAstro)
                let cardWidth = min(geo.size.width * (isClassic ? 0.86 : 0.84), isClassic ? 378 : 362)
                let cardHeight = min(geo.size.height * (isClassic ? 0.76 : 0.68), isClassic ? 588 : 536)
                let baseSlotY = ritualSlotMidY ?? (geo.size.height * 0.5 + (cardStyle == .morningSprout ? 22 : 0) + cardHeight * 0.14)
                let resolvedTreeTarget = treeTargetPoint ?? CGPoint(
                    x: geo.size.width - 56,
                    y: max(58, geo.safeAreaInsets.top + 28)
                )

                ZStack {
                    posterCardContent(width: cardWidth, height: cardHeight, forExport: false)
                }
                .frame(width: cardWidth, height: cardHeight)
                .scaleEffect(isFinaleStage ? 0.94 : appearScale)
                .opacity(isFinaleStage ? 0.0 : appearOpacity)
                .animation(.easeOut(duration: 0.28), value: isFinaleStage)
                // 破框精灵卡向下微移 22pt 为顶部破框留白；其余卡片物理正中
                .position(x: geo.size.width / 2, y: geo.size.height / 2 + (cardStyle == .morningSprout ? 22 : 0))
                .allowsHitTesting(!isFinaleStage)

                // 「森系花信版」连续飞升文字层（春风花瓣版已直接内置于底部专属仪式底座中，避免错位）
                if layoutStyle == .classicSpotlight {
                    ContinuousRitualSpotlightView(
                        prompt: ritualPrompt,
                        stageWidth: min(geo.size.width * 0.88, 360),
                        slotY: baseSlotY,
                        centerY: geo.size.height * 0.48,
                        targetPoint: resolvedTreeTarget,
                        isCharging: isChargingGlow,
                        chargeProgress: chargeProgress,
                        isFinaleStage: isFinaleStage,
                        isConvergingToTree: isFadingOutFinale,
                        isDarkSurface: cardStyle == .classicAstro || cardStyle == .starryNight,
                        inkPrimary: cardStyle.inkPrimary,
                        isFireworkMode: false
                    )
                    .frame(width: geo.size.width, height: geo.size.height)
                    .opacity(appearOpacity)
                    .offset(y: contentOffsetY)
                    .allowsHitTesting(false)
                }
            }
            .coordinateSpace(name: "CelebrationStage")
        }
        .sheet(item: $sharePosterItem) { item in
            ShareActivitySheet(items: [item.image, item.caption])
        }
        .onAppear {
            currentQuote = payload.quote
            currentJoke = payload.jokeQuote ?? ""
            currentAiQuote = payload.aiQuote ?? ""
            currentFortune = payload.fortuneSlip
            isJokeRevealed = false

            // 每次仅按设置中的概率随机呈现 1 种焦点内容
            spotlightMode = pickWeightedSpotlightMode()

            // 1. 底卡轻盈弹出
            withAnimation(.spring(response: 0.40, dampingFraction: 0.78)) {
                appearScale = 1.0
                appearOpacity = 1.0
            }
            // 2. 顶部破框小新芽精灵延迟 Q 弹跳出
            withAnimation(.spring(response: 0.48, dampingFraction: 0.66).delay(0.08)) {
                mascotScale = 1.0
                mascotEnterY = 0
            }
            // 3. 文案与按钮错落上浮显影
            withAnimation(.easeOut(duration: 0.34).delay(0.14)) {
                contentOpacity = 1.0
                contentOffsetY = 0
            }
            // 4. 精灵持续轻柔呼吸浮沉
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true).delay(0.35)) {
                mascotBreathing = true
            }
        }
        .onChange(of: payload.quote) { newQuote in
            if !newQuote.isEmpty {
                withAnimation(.easeInOut(duration: 0.25)) {
                    currentQuote = newQuote
                }
            }
        }
        .onChange(of: payload.jokeQuote) { newJoke in
            if let text = newJoke, !text.isEmpty {
                withAnimation(.easeInOut(duration: 0.25)) {
                    currentJoke = text
                    isJokeRevealed = false
                }
            }
        }
        .onChange(of: payload.aiQuote) { newAi in
            if let text = newAi, !text.isEmpty {
                withAnimation(.easeInOut(duration: 0.25)) {
                    currentAiQuote = text
                }
            }
        }
    }

    @ViewBuilder
    private func posterCardContent(width: CGFloat, height: CGFloat, forExport: Bool) -> some View {
        let style = cardStyle
        let isWaxStampMode = !forExport && layoutStyle == .waxStamp
        let inkPrimary = isWaxStampMode ? Color(hex: 0x1D4231) : style.inkPrimary
        let inkSecondary = isWaxStampMode ? Color(hex: 0x6B513E) : style.inkSecondary
        let cardBorderColor = isWaxStampMode ? Color(hex: 0xE6D8C3) : style.borderColor
        let cardBaseColor = isWaxStampMode ? Color(hex: 0xFBF6EC) : style.canvasBaseColor
        let isDarkCard = !isWaxStampMode && (style == .classicAstro || style == .starryNight)
        let mascotWidth = min(width * 0.54, 182)
        let isSpotlightFocused = !forExport && (isChargingGlow || hasCompletedCharge)

        ZStack(alignment: .top) {
            // 第 1 层：主题底卡
            ZStack {
                cardBaseColor

                if isWaxStampMode {
                    // 火漆盖章版专属：手工棉纸信笺底纹 + 角落尤加利洋甘菊与烫金花边
                    Image("IllustCelebrationWaxStamp")
                        .resizable()
                        .scaledToFill()
                        .frame(width: width, height: height)
                        .clipped()
                } else if style == .classicAstro {
                    // 经典阿童木卡通舞台：旋转金色放射星芒 + 飞天挥拳插画 + 闪烁星尘 + 柔和渐变过渡
                    let artHeight = height * 0.42
                    VStack(spacing: 0) {
                        ZStack {
                            if forExport {
                                SunburstHaloCanvas(
                                    progress: 0.15,
                                    gold: Color(hex: 0xF7C86A),
                                    peach: Color(hex: 0xF16C52)
                                )
                                Image("IllustCelebrationClassic")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: width * 0.88, height: artHeight * 0.94)
                                    .offset(y: 4)
                                FloatingSparklesCanvas(
                                    progress: 0.25,
                                    gold: Color(hex: 0xFFE38F),
                                    cream: Color(hex: 0xFFF6E0),
                                    peach: Color(hex: 0xFF7B61)
                                )
                            } else {
                                TimelineView(.animation) { timeline in
                                    let elapsed = timeline.date.timeIntervalSinceReferenceDate
                                    let t = (elapsed.truncatingRemainder(dividingBy: 9.0)) / 9.0
                                    let bobY = sin(t * 2 * .pi * 2) * 4.0
                                    let scale = 1.0 + sin(t * 2 * .pi) * 0.018

                                    ZStack {
                                        SunburstHaloCanvas(
                                            progress: t,
                                            gold: Color(hex: 0xF7C86A),
                                            peach: Color(hex: 0xF16C52)
                                        )
                                        Image("IllustCelebrationClassic")
                                            .resizable()
                                            .scaledToFit()
                                            .frame(width: width * 0.88, height: artHeight * 0.94)
                                            .scaleEffect(scale)
                                            .offset(y: 4 + bobY)
                                        FloatingSparklesCanvas(
                                            progress: t,
                                            gold: Color(hex: 0xFFE38F),
                                            cream: Color(hex: 0xFFF6E0),
                                            peach: Color(hex: 0xFF7B61)
                                        )
                                    }
                                    .frame(width: width, height: artHeight)
                                    .clipped()
                                }
                            }

                            VStack {
                                Spacer()
                                LinearGradient(
                                    stops: [
                                        .init(color: style.canvasBaseColor.opacity(0.0), location: 0.0),
                                        .init(color: style.canvasBaseColor.opacity(0.42), location: 0.50),
                                        .init(color: style.canvasBaseColor, location: 1.0)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                .frame(height: 64)
                            }
                            .allowsHitTesting(false)
                        }
                        .frame(width: width, height: artHeight)
                        .clipped()

                        Spacer(minLength: 0)
                    }
                } else {
                    Image(style.backgroundImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: width, height: height)
                        .clipped()
                        .opacity(0.96)

                    if !forExport {
                        TimelineView(.animation) { timeline in
                            let elapsed = timeline.date.timeIntervalSinceReferenceDate
                            let t = (elapsed.truncatingRemainder(dividingBy: 10.0)) / 10.0
                            FloatingSparklesCanvas(
                                progress: t,
                                gold: Color(hex: 0xF5D076),
                                cream: style.canvasBaseColor == Color(hex: 0x1A3630) ? Color(hex: 0xFFF6E0) : Color(hex: 0xFFE8B3),
                                peach: Color(hex: 0xF29E74)
                            )
                            .opacity(0.55)
                        }
                    }
                }

                // 右上角极简关闭按钮（导出图隐藏）
                if !forExport {
                    VStack {
                        HStack {
                            Spacer()
                            Button {
                                SensoryFeedbackService.shared.selection()
                                dismissWithCopy()
                            } label: {
                                BotanicalCloseIcon()
                                    .stroke(inkSecondary, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                                    .frame(width: 11, height: 11)
                                    .frame(width: 30, height: 30)
                                    .background(cardBaseColor.opacity(0.75))
                                    .overlay(Circle().stroke(cardBorderColor.opacity(0.85), lineWidth: 0.8))
                                    .clipShape(Circle())
                            }
                            .buttonStyle(ScaleBounceButtonStyle(scale: 0.90))
                        }
                        .padding(.top, 14)
                        .padding(.trailing, 14)
                        Spacer()
                    }
                    .zIndex(5)
                }

                // 卡片内容区：直接排版在画布之上（严格锁定在 width x height 安全框内，绝不撑破上下边界）
                VStack(spacing: 0) {
                    if isWaxStampMode {
                        if style == .morningSprout {
                            Spacer(minLength: 110)
                        } else {
                            Spacer(minLength: 42)
                            Image(systemName: "leaf.circle.fill")
                                .font(.system(size: 24, weight: .semibold))
                                .foregroundColor(Color(hex: 0xC88A3B))
                                .padding(.bottom, 8)
                        }
                    } else if style == .classicAstro {
                        Spacer()
                            .frame(height: height * 0.385)
                    } else if style == .morningSprout {
                        Spacer(minLength: forExport ? 128 : 124)
                    } else {
                        Spacer(minLength: style == .blossomWreath ? 58 : 48)
                        // 第 2 / 3 套卡顶部中央精致主题微徽章
                        Image(systemName: style == .starryNight ? "moon.fill" : "leaf.circle.fill")
                            .font(.system(size: style == .starryNight ? 24 : 26, weight: .semibold))
                            .foregroundColor(style == .starryNight ? Color(hex: 0xF5D076) : Color(hex: 0xD97757))
                            .padding(.bottom, 8)
                    }

                    Group {
                        // 趣味人设称号 + 今日步数战绩（社交晒单一眼看懂）
                        HStack(spacing: 6) {
                            Text(socialPersonaTitle)
                            Text("·")
                            HStack(spacing: 2) {
                                Text("今日第")
                                Text("\(displayedStepNumber)")
                                    .contentTransition(.numericText())
                                Text("步")
                            }
                        }
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(inkSecondary)
                        .tracking(0.5)
                        .padding(.horizontal, style == .classicAstro ? 12 : 10)
                        .padding(.vertical, 4)
                        .background(
                            isDarkCard
                                ? Color(hex: 0xFDF6E7).opacity(0.13)
                                : BotanicalTheme.primary.opacity(0.08)
                        )
                        .overlay(
                            Capsule()
                                .stroke(
                                    isDarkCard
                                        ? Color(hex: 0xF5D28C).opacity(0.38)
                                        : cardBorderColor.opacity(0.9),
                                    lineWidth: 0.9
                                )
                        )
                        .clipShape(Capsule())

                        // 主标题（完成动作名）
                        Text(payload.actionTitle)
                            .font(.system(size: forExport ? 22.5 : (style == .classicAstro ? 22 : 21.5), weight: .heavy, design: .rounded))
                            .foregroundColor(inkPrimary)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, forExport ? 12 : 8)
                            .padding(.horizontal, style == .blossomWreath ? 32 : 22)

                        if forExport {
                            Capsule()
                                .fill(inkSecondary.opacity(0.22))
                                .frame(width: 32, height: 2)
                                .padding(.top, 14)
                        }

                        // 唯一焦点区（彩虹屁/诗句）
                        SingleSpotlightContent(
                            mode: spotlightMode,
                            quote: currentQuote.isEmpty ? payload.quote : currentQuote,
                            joke: currentJoke.isEmpty ? (payload.jokeQuote ?? "") : currentJoke,
                            fortune: currentFortune ?? payload.fortuneSlip,
                            isJokeRevealed: isJokeRevealed,
                            isClassic: style == .classicAstro,
                            isDarkSurface: isDarkCard,
                            inkPrimary: inkPrimary,
                            inkSecondary: inkSecondary,
                            isBlossom: style == .blossomWreath,
                            forExport: forExport,
                            onTap: {
                                handleSpotlightTap()
                            }
                        )
                        .layoutPriority(1)
                        .padding(.horizontal, style == .classicAstro ? 20 : 10)
                        .padding(.top, forExport ? 8 : (style == .classicAstro ? 10 : 6))
                    }
                    .opacity((isSpotlightFocused || ((layoutStyle == .classicFirework || layoutStyle == .waxStamp) && isChargingGlow)) ? 0.28 : 1.0)
                    .blur(radius: (isSpotlightFocused || ((layoutStyle == .classicFirework || layoutStyle == .waxStamp) && isChargingGlow)) ? 1.2 : 0.0)
                    .animation(.easeInOut(duration: 0.24), value: isSpotlightFocused)
                    .animation(.easeInOut(duration: 0.22), value: isChargingGlow)

                    Spacer(minLength: forExport ? 14 : 6)

                    if let tip = inlineTip, !forExport {
                        Text(tip)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor((style == .classicAstro || style == .starryNight) ? Color(hex: 0xFFE38F) : BotanicalTheme.primary)
                            .padding(.bottom, 5)
                            .transition(.opacity)
                    }

                    if forExport {
                        ExportSocialFooter(
                            treeName: currentTreeSpeciesName,
                            totalShineCount: appState.shineRecords.count,
                            inkPrimary: inkPrimary,
                            inkSecondary: inkSecondary,
                            borderColor: style.borderColor,
                            isDarkSurface: style == .starryNight || style == .classicAstro
                        )
                        .padding(.horizontal, style == .blossomWreath ? 26 : 20)
                        .padding(.bottom, 20)
                    } else {
                        if layoutStyle == .waxStamp {
                            // 火漆盖章版（Slide-to-Stamp）：无白框直融宣纸手账 + 横向滑动自动落印 + 三段式机械触觉
                            PullToStampDockView(
                                ritualPrompt: ritualPrompt,
                                onDragStateChanged: { dragging, progress in
                                    isChargingGlow = dragging
                                    chargeProgress = progress
                                },
                                onStamped: {
                                    handleStampComplete()
                                },
                                onTapHint: {
                                    SensoryFeedbackService.shared.lightTap()
                                    showTip("按住左侧小芽向右滑到底，即可自动落印发光")
                                }
                            )
                            .padding(.horizontal, 20)
                            .padding(.bottom, 8)
                        } else if layoutStyle == .classicFirework {
                            // 春风花瓣版：动静上下分区 — 底部专属仪式底座（醒目庆祝行动 + 蜡封印章一体舞台）
                            let chargeClamped = max(0.0, min(1.0, chargeProgress))
                            let glowStrength = isChargingGlow ? chargeClamped : 0.0
                            let actionTextColor = isDarkCard ? Color(hex: 0xFFF7E4) : Color(hex: 0x164E35)
                            let tagColor = isDarkCard ? Color(hex: 0xFFE38F) : BotanicalTheme.primary
                            let dockFillColor = isDarkCard
                                ? Color.white.opacity(0.11 + 0.05 * glowStrength)
                                : Color.white.opacity(0.78 + 0.14 * glowStrength)
                            let dockBorderColor = isChargingGlow
                                ? Color(hex: 0xF5B942).opacity(0.45 + 0.50 * glowStrength)
                                : (isDarkCard ? Color(hex: 0xFFE38F).opacity(0.24) : BotanicalTheme.primary.opacity(0.16))

                            VStack(spacing: 10) {
                                // 顶部极简引导小标
                                HStack(spacing: 5) {
                                    Image(systemName: "sparkles")
                                        .font(.system(size: 10.5, weight: .bold))
                                    Text(isChargingGlow ? "保持这个动作，感受此刻发光" : "此刻微庆祝 · 边做边按住印章")
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                }
                                .foregroundColor(tagColor)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 3.5)
                                .background(tagColor.opacity(isDarkCard ? 0.16 : 0.10))
                                .clipShape(Capsule())

                                // 高对比度大号醒目庆祝行动
                                Text(ritualPrompt)
                                    .font(.system(size: 17.5, weight: .heavy, design: .rounded))
                                    .foregroundColor(actionTextColor)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .shadow(
                                        color: isChargingGlow
                                            ? Color(hex: 0xF5C259).opacity(0.45 * glowStrength)
                                            : Color.clear,
                                        radius: 8,
                                        y: 0
                                    )
                                    .padding(.horizontal, 8)

                                // 蜡封印章直接坐落在底座中
                                ChargeToShineButton(
                                    label: "按住发光",
                                    chargingLabel: "正在共振...",
                                    completedLabel: "已发光",
                                    allowQuickTapClose: false,
                                    accentColor: style.buttonAccent,
                                    secondaryAccentColor: style.buttonSecondaryAccent,
                                    borderColor: style.buttonBorder,
                                    textColor: inkSecondary,
                                    chargingTextColor: isDarkCard ? Color(hex: 0xFFE38F) : Color(hex: 0x9A6108),
                                    onChargeTick: { p in
                                        SensoryFeedbackService.shared.chargeTick(progress: p)
                                        handleInteractionProgress(p)
                                    },
                                    onCharged: {
                                        handleInteractionComplete()
                                    },
                                    onPressEnd: {
                                        guard !hasCompletedCharge else { return }
                                        withAnimation(.easeOut(duration: 0.22)) {
                                            isChargingGlow = false
                                            chargeProgress = 0
                                        }
                                    },
                                    onShortPressHint: {
                                        SensoryFeedbackService.shared.selection()
                                        showTip("长按下方印章，配合上面动作感受发光")
                                    },
                                    useOrbPulse: true
                                )
                                .frame(width: 132)
                                .padding(.top, 2)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 16)
                            .padding(.top, 14)
                            .padding(.bottom, 10)
                            .background(
                                ZStack {
                                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                                        .fill(dockFillColor)

                                    if isChargingGlow {
                                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                                            .fill(
                                                RadialGradient(
                                                    colors: [
                                                        Color(hex: 0xFFE8A3).opacity(0.28 * glowStrength),
                                                        Color.clear
                                                    ],
                                                    center: .center,
                                                    startRadius: 10,
                                                    endRadius: 150
                                                )
                                            )
                                    }
                                }
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .stroke(dockBorderColor, lineWidth: isChargingGlow ? (1.2 + 1.1 * glowStrength) : 1.0)
                            )
                            .shadow(
                                color: isChargingGlow
                                    ? Color(hex: 0xF5B942).opacity(0.32 * glowStrength)
                                    : Color.black.opacity(isDarkCard ? 0.16 : 0.045),
                                radius: isChargingGlow ? 16 : 10,
                                y: isChargingGlow ? 0 : 4
                            )
                            .padding(.horizontal, style == .blossomWreath ? 22 : 18)
                            .padding(.bottom, 6)
                        } else {
                            // 森系花信版：保留唯一连续飞升文字层的精确占位槽 + 蜡封印章
                            Color.clear
                                .frame(height: 50)
                                .background(
                                    GeometryReader { slotGeo in
                                        let midY = slotGeo.frame(in: .named("CelebrationStage")).midY
                                        Color.clear
                                            .onAppear {
                                                if !isFinaleStage, abs((ritualSlotMidY ?? 0) - midY) > 0.5 {
                                                    ritualSlotMidY = midY
                                                }
                                            }
                                            .onChange(of: midY) { newY in
                                                if !isFinaleStage, abs((ritualSlotMidY ?? 0) - newY) > 0.5 {
                                                    ritualSlotMidY = newY
                                                }
                                            }
                                    }
                                )
                                .padding(.horizontal, 16)
                                .padding(.bottom, 8)

                            ChargeToShineButton(
                                label: "按住发光",
                                chargingLabel: "正在共振...",
                                completedLabel: "已发光",
                                allowQuickTapClose: false,
                                accentColor: style.buttonAccent,
                                secondaryAccentColor: style.buttonSecondaryAccent,
                                borderColor: style.buttonBorder,
                                textColor: inkSecondary,
                                chargingTextColor: isDarkCard ? Color(hex: 0xFFE38F) : Color(hex: 0x9A6108),
                                onChargeTick: { p in
                                    SensoryFeedbackService.shared.chargeTick(progress: p)
                                    handleInteractionProgress(p)
                                },
                                onCharged: {
                                    handleInteractionComplete()
                                },
                                onPressEnd: {
                                    guard !hasCompletedCharge else { return }
                                    withAnimation(.easeOut(duration: 0.22)) {
                                        isChargingGlow = false
                                        chargeProgress = 0
                                    }
                                },
                                onShortPressHint: {
                                    SensoryFeedbackService.shared.selection()
                                    showTip("长按下方印章，配合上面动作感受发光")
                                },
                                useOrbPulse: true
                            )
                            .frame(width: 132)
                        }

                        // 极简辅助操作（融合在水彩纸底上的半透明轻文字：换一个 · 存海报 · 分享海报）
                        HStack(spacing: 14) {
                            Button {
                                handleSwitchSpotlight()
                            } label: {
                                HStack(spacing: 4) {
                                    if isSwitchingSpotlight {
                                        ProgressView()
                                            .tint(inkSecondary)
                                            .scaleEffect(0.68)
                                    } else {
                                        FeatherStarPenIcon()
                                            .stroke(inkSecondary, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
                                            .frame(width: 11.5, height: 11.5)
                                    }
                                    Text("换一个")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundColor(inkSecondary)
                                }
                                .padding(.vertical, 6)
                                .padding(.horizontal, 8)
                            }
                            .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                            .disabled(isSwitchingSpotlight)

                            Button {
                                savePosterToPhotos(width: width, height: height)
                            } label: {
                                HStack(spacing: 4) {
                                    if isSavingPoster {
                                        ProgressView()
                                            .tint(inkSecondary)
                                            .scaleEffect(0.68)
                                    } else {
                                        ArtFrameSaveIcon()
                                            .stroke(inkSecondary, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
                                            .frame(width: 11.5, height: 11.5)
                                    }
                                    Text(isSavingPoster ? "保存中" : "存海报")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundColor(inkSecondary)
                                }
                                .padding(.vertical, 6)
                                .padding(.horizontal, 8)
                            }
                            .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                            .disabled(isSavingPoster || isPreparingShare)

                            Button {
                                sharePosterToSystem(width: width, height: height)
                            } label: {
                                HStack(spacing: 4) {
                                    if isPreparingShare {
                                        ProgressView()
                                            .tint(inkSecondary)
                                            .scaleEffect(0.68)
                                    } else {
                                        SharePlaneIcon()
                                            .stroke(inkSecondary, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
                                            .frame(width: 11.5, height: 11.5)
                                    }
                                    Text(isPreparingShare ? "生成中" : "分享海报")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundColor(inkSecondary)
                                }
                                .padding(.vertical, 6)
                                .padding(.horizontal, 8)
                            }
                            .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                            .disabled(isSavingPoster || isPreparingShare)
                        }
                        .padding(.horizontal, style == .blossomWreath ? 12 : 0)
                        .padding(.vertical, style == .blossomWreath ? 2 : 0)
                        .background(
                            Capsule()
                                .fill(style == .blossomWreath ? cardBaseColor.opacity(0.86) : Color.clear)
                        )
                        .padding(.top, 8)
                        .padding(.bottom, 16)
                        .opacity(isSpotlightFocused ? 0.24 : 1.0)
                        .animation(.easeInOut(duration: 0.24), value: isSpotlightFocused)
                    }
                }
                .frame(width: width, height: height)
                .opacity(forExport ? 1.0 : contentOpacity)
                .offset(y: forExport ? 0 : contentOffsetY)
            }
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .stroke(cardBorderColor, lineWidth: 1.2)
            )
            .shadow(color: Color.black.opacity(0.24), radius: 34, y: 18)

            // 第 2 层：晨光精灵卡展示物理破框小新芽精灵贴纸
            if style == .morningSprout {
                ZStack {
                    if isChargingGlow && !forExport {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [
                                        Color(hex: 0xFFE38F).opacity(0.42 + 0.35 * chargeProgress),
                                        Color(hex: 0xF5B942).opacity(0.20 * chargeProgress),
                                        .clear
                                    ],
                                    center: .center,
                                    startRadius: 8,
                                    endRadius: mascotWidth * 0.54
                                )
                            )
                            .frame(width: mascotWidth * 1.15, height: mascotWidth * 1.15)
                            .scaleEffect(1.18 - 0.34 * CGFloat(chargeProgress))
                            .transition(.opacity)
                    }

                    Image("IllustCelebrationMascot")
                        .resizable()
                        .scaledToFit()
                        .frame(width: mascotWidth)
                        .shadow(color: Color(hex: 0x4A6B56).opacity(0.20), radius: 14, y: 8)
                }
                .offset(
                    y: (forExport ? -64 : -72 + mascotEnterY + (mascotBreathing ? -4.5 : 2.5))
                )
                .rotationEffect(.degrees(forExport ? 0 : (mascotBreathing ? 1.2 : -1.2)))
                .scaleEffect(forExport ? 1.0 : mascotScale)
                .opacity(isSpotlightFocused ? 0.60 : 1.0)
                .animation(.easeInOut(duration: 0.24), value: isSpotlightFocused)
                .allowsHitTesting(false)
            }
        }
        // 为导出图保留顶部破框安全边距，避免导出截图头部被裁切
        .padding(.top, (forExport && style == .morningSprout) ? 74 : 0)
    }

    private var combinedCopyText: String {
        let active = currentQuote.isEmpty ? payload.quote : currentQuote
        return active.isEmpty ? payload.actionTitle : active
    }

    private func handleInteractionProgress(_ p: Double) {
        let clamped = max(0, min(1, p))
        chargeProgress = clamped
        if clamped > 0.01 && !isChargingGlow {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                isChargingGlow = true
            }
        } else if clamped <= 0.01 && isChargingGlow && !hasCompletedCharge {
            withAnimation(.easeOut(duration: 0.22)) {
                isChargingGlow = false
            }
        }
    }

    private func handleStampComplete() {
        guard !hasCompletedCharge else { return }
        appState.confirmPendingCelebration()
        SensoryFeedbackService.shared.stampImpactConfirm(
            soundEnabled: appState.soundEnabled,
            soundPack: appState.soundPack
        )
        UIPasteboard.general.string = combinedCopyText
        onFireworkBurst?()

        withAnimation(.spring(response: 0.26, dampingFraction: 0.72)) {
            hasCompletedCharge = true
            isChargingGlow = false
            chargeProgress = 1.0
        }

        // 停留 0.62 秒欣赏烫金蜡封落印与小芽欢呼关键帧，再丝滑收起
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.62) {
            if let onChargedDismiss {
                onChargedDismiss()
            } else {
                onDismiss()
            }
        }
    }

    private func handleInteractionComplete() {
        guard !hasCompletedCharge else { return }
        // 只有按住下方印章蓄力完成，才真正提交并完成该任务
        appState.confirmPendingCelebration()
        SensoryFeedbackService.shared.celebrateGrand(
            soundEnabled: appState.soundEnabled,
            soundPack: appState.soundPack
        )
        UIPasteboard.general.string = combinedCopyText

        if layoutStyle == .classicFirework {
            // 0ms 零延迟：震动、音效与唯一一次全屏烟花同频绽放，同时卡片与遮罩丝滑淡出不闪屏
            onFireworkBurst?()
            withAnimation(.easeOut(duration: 0.18)) {
                hasCompletedCharge = true
                isChargingGlow = false
                chargeProgress = 1.0
                isFinaleStage = true
                isFadingOutFinale = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) {
                if let onChargedDismiss {
                    onChargedDismiss()
                } else {
                    onDismiss()
                }
            }
            return
        }

        withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
            hasCompletedCharge = true
            isChargingGlow = false
            chargeProgress = 1.0
            isFinaleStage = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.15) {
            withAnimation(.easeInOut(duration: 0.56)) {
                isFadingOutFinale = true
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.71) {
            SensoryFeedbackService.shared.lightTap()
            if let onChargedDismiss {
                onChargedDismiss()
            } else {
                onDismiss()
            }
        }
    }

    /// 点击右上角 × 或黑色遮罩关闭：取消本次待完成动作，不完成任务、不复制文案
    private func dismissWithCopy() {
        SensoryFeedbackService.shared.lightTap()
        onDismiss()
    }

    private func showTip(_ message: String) {
        inlineTip = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            if inlineTip == message {
                inlineTip = nil
            }
        }
    }

    private func handleSpotlightTap() {
        switch spotlightMode {
        case .praise:
            let active = currentQuote.isEmpty ? payload.quote : currentQuote
            guard !active.isEmpty else { return }
            UIPasteboard.general.string = active
            SensoryFeedbackService.shared.lightTap()
            showTip("已复制这句鼓励")
        case .joke:
            let active = currentJoke.isEmpty ? (payload.jokeQuote ?? "") : currentJoke
            guard !active.isEmpty else { return }
            UIPasteboard.general.string = active
            SensoryFeedbackService.shared.lightTap()
            showTip("已复制冷笑话 ❄️")
        case .fortune:
            if let f = currentFortune ?? payload.fortuneSlip {
                UIPasteboard.general.string = "【\(f.rarity.badgeText) \(f.signTitle)】宜：\(f.yiText) · 忌：\(f.jiText)"
                SensoryFeedbackService.shared.lightTap()
                showTip("已复制今日幸运签")
            }
        }
    }

    private func pickWeightedSpotlightMode() -> SpotlightMode {
        let r = max(0, appState.rainbowRatio)
        let f = max(0, appState.fortuneRatio)
        let j = max(0, appState.coldJokeRatio)
        let total = r + f + j
        if total <= 0 { return .praise }
        let roll = Int.random(in: 0..<total)
        if roll < r {
            return .praise
        } else if roll < r + f {
            return .fortune
        } else {
            return .joke
        }
    }

    private func handleSwitchSpotlight() {
        guard !isSwitchingSpotlight else { return }
        isSwitchingSpotlight = true
        SensoryFeedbackService.shared.selection()
        let nextMode = pickWeightedSpotlightMode()
        Task {
            switch nextMode {
            case .praise:
                let nextQuote = await appState.pickNextRainbowQuote()
                await MainActor.run {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                        spotlightMode = .praise
                        currentQuote = nextQuote
                    }
                    innerBurstId += 1
                    isSwitchingSpotlight = false
                }
            case .joke:
                let nextJoke = await appState.pickNextColdJokeQuote()
                await MainActor.run {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                        spotlightMode = .joke
                        currentJoke = nextJoke
                        isJokeRevealed = false
                    }
                    innerBurstId += 1
                    isSwitchingSpotlight = false
                }
            case .fortune:
                let currentId = (currentFortune ?? payload.fortuneSlip)?.id
                let nextFortune = CelebrationLibrary.fortuneSlips
                    .filter { $0.id != currentId }
                    .randomElement() ?? CelebrationLibrary.fortuneSlips[0]
                await MainActor.run {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                        spotlightMode = .fortune
                        currentFortune = nextFortune
                    }
                    innerBurstId += 1
                    isSwitchingSpotlight = false
                }
            }
        }
    }

    @MainActor
    private func renderPosterImage(width: CGFloat, height: CGFloat) -> UIImage? {
        let style = cardStyle
        let exportCardW: CGFloat = 356
        let exportCardH: CGFloat = (style == .classicAstro) ? 476 : 426
        let topPad: CGFloat = (style == .morningSprout) ? 74 : 26
        let sidePad: CGFloat = 24
        let bottomPad: CGFloat = 26

        let backdropColors: [Color] = {
            switch style {
            case .morningSprout:
                return [Color(hex: 0xE7F1EA), Color(hex: 0xF5EFE2)]
            case .starryNight:
                return [Color(hex: 0x10231F), Color(hex: 0x1E3D36)]
            case .blossomWreath:
                return [Color(hex: 0xF7EBE6), Color(hex: 0xFBF4EC)]
            case .classicAstro:
                return [Color(hex: 0x004B4A), Color(hex: 0x0A7876)]
            }
        }()

        let exportView = ZStack {
            LinearGradient(
                colors: backdropColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            posterCardContent(width: exportCardW, height: exportCardH, forExport: true)
                .frame(width: exportCardW, height: exportCardH)
                .padding(.top, topPad)
                .padding(.bottom, bottomPad)
                .padding(.horizontal, sidePad)
        }
        .frame(
            width: exportCardW + sidePad * 2,
            height: exportCardH + topPad + bottomPad
        )
        .environmentObject(appState)
        .environmentObject(proStore)

        let renderer = ImageRenderer(content: exportView)
        renderer.scale = 3.0
        return renderer.uiImage
    }

    @MainActor
    private func savePosterToPhotos(width: CGFloat, height: CGFloat) {
        isSavingPoster = true
        if let uiImage = renderPosterImage(width: width, height: height) {
            UIImageWriteToSavedPhotosAlbum(uiImage, nil, nil, nil)
            SensoryFeedbackService.shared.celebrateGrand(
                soundEnabled: false,
                soundPack: appState.soundPack
            )
            showTip("高清发光海报已保存至系统相册")
        } else {
            showTip("海报生成失败，请重试")
        }
        isSavingPoster = false
    }

    @MainActor
    private func sharePosterToSystem(width: CGFloat, height: CGFloat) {
        isPreparingShare = true
        if let uiImage = renderPosterImage(width: width, height: height) {
            SensoryFeedbackService.shared.lightTap()
            let caption = "刚完成「\(payload.actionTitle)」，喜提「\(socialPersonaTitle)」称号（今日第 \(appState.todayShineCount) 步）#微步MicroAction"
            sharePosterItem = SharePosterItem(image: uiImage, caption: caption)
        } else {
            showTip("海报生成失败，请重试")
        }
        isPreparingShare = false
    }
}

/// 10 条柔和旋转放射星芒光束
private struct SunburstHaloCanvas: View {
    let progress: Double
    let gold: Color
    let peach: Color

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.45)
            let maxR = max(size.width, size.height) * 0.72
            let baseAngle = progress * 2 * .pi
            let pulse = 0.88 + sin(progress * 4 * .pi) * 0.12

            let haloRect = CGRect(
                x: center.x - maxR * 0.65,
                y: center.y - maxR * 0.65,
                width: maxR * 1.3,
                height: maxR * 1.3
            )
            context.fill(
                Path(ellipseIn: haloRect),
                with: .radialGradient(
                    Gradient(colors: [
                        gold.opacity(0.18 * pulse),
                        peach.opacity(0.08 * pulse),
                        .clear
                    ]),
                    center: center,
                    startRadius: 0,
                    endRadius: maxR * 0.65
                )
            )

            let rayCount = 10
            for i in 0..<rayCount {
                let a = baseAngle + Double(i) * (2 * .pi / Double(rayCount))
                let halfSpan = 0.085
                var path = Path()
                path.move(to: center)
                path.addLine(to: CGPoint(
                    x: center.x + cos(a - halfSpan) * maxR,
                    y: center.y + sin(a - halfSpan) * maxR
                ))
                path.addLine(to: CGPoint(
                    x: center.x + cos(a + halfSpan) * maxR,
                    y: center.y + sin(a + halfSpan) * maxR
                ))
                path.closeSubpath()
                context.fill(
                    path,
                    with: .radialGradient(
                        Gradient(colors: [gold.opacity(i % 2 == 0 ? 0.12 : 0.06), .clear]),
                        center: center,
                        startRadius: 0,
                        endRadius: maxR
                    )
                )
            }
        }
        .allowsHitTesting(false)
    }
}

/// 14 颗缓缓飘升闪烁的四角星尘
private struct FloatingSparklesCanvas: View {
    let progress: Double
    let gold: Color
    let cream: Color
    let peach: Color

    private let seeds: [(Double, Double, Double, Double, Int)] = [
        (0.12, 0.85, 0.00, 4.5, 0),
        (0.24, 0.72, 0.14, 3.2, 1),
        (0.36, 0.90, 0.28, 5.0, 2),
        (0.52, 0.80, 0.41, 3.8, 0),
        (0.68, 0.88, 0.56, 4.6, 1),
        (0.82, 0.76, 0.72, 3.4, 2),
        (0.91, 0.92, 0.19, 4.0, 0),
        (0.18, 0.45, 0.63, 3.0, 1),
        (0.44, 0.36, 0.84, 3.8, 2),
        (0.75, 0.42, 0.35, 4.2, 0),
        (0.60, 0.58, 0.91, 3.1, 1),
        (0.30, 0.62, 0.48, 3.6, 2),
        (0.86, 0.55, 0.08, 3.2, 0),
        (0.08, 0.54, 0.76, 2.8, 1)
    ]

    var body: some View {
        Canvas { context, size in
            let palette = [gold, cream, peach]
            for s in seeds {
                let t = (progress + s.2).truncatingRemainder(dividingBy: 1.0)
                let x = size.width * s.0 + sin(t * 4 * .pi) * 6.0
                let y = size.height * (s.1 - t * 0.55)
                let alpha = max(0, min(1, sin(t * .pi))) * 0.85
                let r = s.3 * (0.7 + 0.3 * sin(t * .pi))
                let color = palette[s.4].opacity(alpha)

                let dot = Path(ellipseIn: CGRect(x: x - r * 0.55, y: y - r * 0.55, width: r * 1.1, height: r * 1.1))
                context.fill(dot, with: .color(color))
            }
        }
        .allowsHitTesting(false)
    }
}

/// 定制手绘感交叉关闭图标
private struct BotanicalCloseIcon: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let inset = rect.width * 0.08
        p.move(to: CGPoint(x: rect.minX + inset, y: rect.minY + inset))
        p.addQuadCurve(
            to: CGPoint(x: rect.maxX - inset, y: rect.maxY - inset),
            control: CGPoint(x: rect.midX + rect.width * 0.06, y: rect.midY - rect.height * 0.04)
        )
        p.move(to: CGPoint(x: rect.maxX - inset, y: rect.minY + inset))
        p.addQuadCurve(
            to: CGPoint(x: rect.minX + inset, y: rect.maxY - inset),
            control: CGPoint(x: rect.midX - rect.width * 0.06, y: rect.midY - rect.height * 0.04)
        )
        return p
    }
}

/// 定制星芒羽毛笔矢量图标（替代通用 sparkles）
private struct FeatherStarPenIcon: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let h = rect.height
        // 四角小星芒
        p.move(to: CGPoint(x: w * 0.72, y: h * 0.06))
        p.addLine(to: CGPoint(x: w * 0.72, y: h * 0.34))
        p.move(to: CGPoint(x: w * 0.58, y: h * 0.20))
        p.addLine(to: CGPoint(x: w * 0.86, y: h * 0.20))
        // 羽毛笔叶片弧线
        p.move(to: CGPoint(x: w * 0.14, y: h * 0.88))
        p.addQuadCurve(
            to: CGPoint(x: w * 0.64, y: h * 0.36),
            control: CGPoint(x: w * 0.26, y: h * 0.52)
        )
        p.addQuadCurve(
            to: CGPoint(x: w * 0.24, y: h * 0.78),
            control: CGPoint(x: w * 0.56, y: h * 0.68)
        )
        return p
    }
}

/// 定制画框收藏矢量图标（替代通用下载图标）
private struct ArtFrameSaveIcon: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let h = rect.height
        // 下方相框托盘
        p.move(to: CGPoint(x: w * 0.12, y: h * 0.58))
        p.addLine(to: CGPoint(x: w * 0.12, y: h * 0.86))
        p.addLine(to: CGPoint(x: w * 0.88, y: h * 0.86))
        p.addLine(to: CGPoint(x: w * 0.88, y: h * 0.58))
        // 中央落下小箭头
        p.move(to: CGPoint(x: w * 0.50, y: h * 0.14))
        p.addLine(to: CGPoint(x: w * 0.50, y: h * 0.64))
        p.move(to: CGPoint(x: w * 0.31, y: h * 0.45))
        p.addLine(to: CGPoint(x: w * 0.50, y: h * 0.65))
        p.addLine(to: CGPoint(x: w * 0.69, y: h * 0.45))
        return p
    }
}

/// 定制纸飞机分享矢量图标
private struct SharePlaneIcon: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let h = rect.height
        p.move(to: CGPoint(x: w * 0.10, y: h * 0.48))
        p.addLine(to: CGPoint(x: w * 0.90, y: h * 0.14))
        p.addLine(to: CGPoint(x: w * 0.60, y: h * 0.88))
        p.addLine(to: CGPoint(x: w * 0.44, y: h * 0.56))
        p.closeSubpath()
        p.move(to: CGPoint(x: w * 0.44, y: h * 0.56))
        p.addLine(to: CGPoint(x: w * 0.90, y: h * 0.14))
        return p
    }
}

private struct SharePosterItem: Identifiable {
    let id = UUID()
    let image: UIImage
    let caption: String
}

/// iOS 原生分享面板封装（一键直发微信/小红书/朋友圈/相册）
private struct ShareActivitySheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// 庆祝页唯一焦点模式（每次只展示其中 1 种，彻底避免多卡片堆砌）
private enum SpotlightMode: CaseIterable {
    case praise
    case joke
    case fortune
}

/// 极简呼吸感主内容区：无多余边框盒子，文字直接融于水彩留白之上（classicAstro 保留奶油复古底块）
private struct SingleSpotlightContent: View {
    let mode: SpotlightMode
    let quote: String
    let joke: String
    let fortune: MicroFortuneSlip?
    let isJokeRevealed: Bool
    let isClassic: Bool
    var isEditorialPostcard: Bool = false
    let isDarkSurface: Bool
    let inkPrimary: Color
    let inkSecondary: Color
    let isBlossom: Bool
    let forExport: Bool
    let onTap: () -> Void

    private var textColor: Color {
        if isClassic { return Color(hex: 0x005251) }
        if isEditorialPostcard { return inkPrimary }
        return inkSecondary
    }

    private var highlightColor: Color {
        if isClassic { return Color(hex: 0x005251) }
        return inkPrimary
    }

    var body: some View {
        Button(action: onTap) {
            Group {
                switch mode {
                case .praise:
                    if quote.isEmpty {
                        HStack(spacing: 6) {
                            ProgressView()
                                .tint(textColor)
                                .scaleEffect(0.78)
                            Text("正在准备专属鼓励...")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(textColor.opacity(0.82))
                        }
                    } else {
                        Text(quote)
                            .id("praise-\(quote)")
                            .font(.system(
                                size: isEditorialPostcard ? 17.5 : 15.5,
                                weight: isClassic ? .bold : .medium,
                                design: isEditorialPostcard ? .serif : .default
                            ))
                            .foregroundColor(textColor)
                            .multilineTextAlignment(.center)
                            .lineSpacing(isEditorialPostcard ? 6.5 : 4.5)
                            .lineLimit(5)
                            .minimumScaleFactor(0.78)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                case .joke:
                    if joke.isEmpty {
                        HStack(spacing: 6) {
                            ProgressView()
                                .tint(textColor)
                                .scaleEffect(0.78)
                            Text("正在准备冷笑话...")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(textColor.opacity(0.82))
                        }
                    } else {
                        Text(joke)
                            .id("joke-\(joke)")
                            .font(.system(size: 15, weight: isClassic ? .bold : .medium))
                            .foregroundColor(textColor)
                            .multilineTextAlignment(.center)
                            .lineSpacing(4.2)
                            .lineLimit(6)
                            .minimumScaleFactor(0.76)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                case .fortune:
                    if let f = fortune {
                        VStack(spacing: 6) {
                            Text("\(f.rarity.badgeText) · \(f.signTitle)")
                                .font(.system(
                                    size: isEditorialPostcard ? 14.5 : 13.5,
                                    weight: .bold,
                                    design: isEditorialPostcard ? .serif : .default
                                ))
                                .foregroundColor(
                                    f.rarity == .ssr
                                        ? (isClassic ? Color(hex: 0xA85800) : Color(hex: 0xD99021))
                                        : highlightColor
                                )

                            Text("宜 \(f.yiText)   ·   忌 \(f.jiText)")
                                .font(.system(
                                    size: isEditorialPostcard ? 16.5 : 15,
                                    weight: isEditorialPostcard ? .medium : .semibold,
                                    design: isEditorialPostcard ? .serif : .default
                                ))
                                .foregroundColor(textColor)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text(quote)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(textColor)
                            .multilineTextAlignment(.center)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, isClassic ? 18 : (isBlossom ? 32 : 24))
            .padding(.vertical, isClassic ? 13 : 10)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(isClassic ? Color(hex: 0xFBF3E0) : Color.clear)
            )
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
        .disabled(forExport)
    }
}

/// 社交晒单级海报导出底栏（杂志日签日历印章 + 森林成长印记 + 微步署名）
private struct ExportSocialFooter: View {
    let treeName: String
    let totalShineCount: Int
    let inkPrimary: Color
    let inkSecondary: Color
    let borderColor: Color
    let isDarkSurface: Bool

    private var dayText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd"
        return formatter.string(from: Date())
    }

    private var monthText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月"
        return formatter.string(from: Date())
    }

    var body: some View {
        HStack(spacing: 11) {
            // 左侧日历印章
            VStack(spacing: 0) {
                Text(monthText)
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundColor(inkSecondary.opacity(0.85))
                Text(dayText)
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundColor(inkPrimary)
                    .lineLimit(1)
            }
            .frame(width: 38, height: 38)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isDarkSurface ? Color.white.opacity(0.10) : Color.white.opacity(0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(borderColor.opacity(0.80), lineWidth: 0.9)
            )

            // 中间森林印记
            VStack(alignment: .leading, spacing: 2.5) {
                HStack(spacing: 4) {
                    Image(systemName: "tree.fill")
                        .font(.system(size: 10, weight: .bold))
                    Text("\(treeName) · 累计 \(totalShineCount) 次发光")
                        .font(.system(size: 11, weight: .bold))
                        .lineLimit(1)
                }
                .foregroundColor(inkPrimary.opacity(0.90))

                Text("把每一件小事，种成心里的森林")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(inkSecondary.opacity(0.85))
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            // 右侧微步署名
            HStack(spacing: 3.5) {
                FeatherStarPenIcon()
                    .stroke(inkSecondary, style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round))
                    .frame(width: 10, height: 10)
                Text("微步记")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.6)
            }
            .foregroundColor(inkSecondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(isDarkSurface ? Color.white.opacity(0.08) : Color.white.opacity(0.55))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(borderColor.opacity(0.75), lineWidth: 0.9)
        )
    }
}

/// 一镜到底庆祝动作舞台：
/// 1) 破壳瞬间：文字从卡片槽位连续放大滑升至屏幕正中，同步从文字背后向四周炸开「暖金光尘 + 花瓣/叶瓣微粒」烟花；
/// 2) 1.15s 后：烟花微粒向中心漩涡收拢，文字与光晕顺滑缩小并沿柔和弧线飞入顶部「微步成长树」苗中。
private struct ContinuousRitualSpotlightView: View {
    let prompt: String
    let stageWidth: CGFloat
    let slotY: CGFloat
    let centerY: CGFloat
    let targetPoint: CGPoint
    let isCharging: Bool
    let chargeProgress: Double
    let isFinaleStage: Bool
    let isConvergingToTree: Bool
    let isDarkSurface: Bool
    let inkPrimary: Color
    var isFireworkMode: Bool = false

    @State private var finaleStartDate: Date? = nil
    @State private var convergeStartDate: Date? = nil
    @State private var chargeStartDate: Date? = nil

    private struct CornerAccent: Identifiable {
        let id: Int
        let imageName: String
        let xOffset: CGFloat
        let yOffset: CGFloat
        let size: CGFloat
        let delay: Double
        let baseAngle: Double
        let swayAmp: Double
    }

    private struct FireworkParticle: Identifiable {
        let id: Int
        let angle: Double
        let distance: CGFloat
        let size: CGFloat
        let isPetal: Bool
        let colorHex: UInt32
        let delay: Double
        let spinSpeed: Double
    }

    private let cornerAccents: [CornerAccent] = [
        CornerAccent(id: 0, imageName: "IllustStarBlossom", xOffset: -124, yOffset: -54, size: 26, delay: 0.04, baseAngle: -16, swayAmp: 14),
        CornerAccent(id: 1, imageName: "IllustLeafSakura", xOffset: 122, yOffset: -50, size: 34, delay: 0.08, baseAngle: 22, swayAmp: -12),
        CornerAccent(id: 2, imageName: "IllustLeafSakura", xOffset: -116, yOffset: 52, size: 32, delay: 0.10, baseAngle: -24, swayAmp: 12),
        CornerAccent(id: 3, imageName: "IllustStarBlossom", xOffset: 120, yOffset: 50, size: 24, delay: 0.06, baseAngle: 14, swayAmp: -16)
    ]

    private static let fireworkParticles: [FireworkParticle] = {
        let palette: [UInt32] = [0xFFD66B, 0xFFF0B3, 0x8ED19E, 0xF7B7C5, 0xA8DFB5, 0xFFE38F]
        var list: [FireworkParticle] = []
        for idx in 0..<40 {
            let baseAngle = (Double(idx) / 40.0) * Double.pi * 2.0
            let jitter = Double((idx * 37) % 19 - 9) * 0.025
            let ringFactor: CGFloat = idx % 3 == 0 ? 1.0 : (idx % 3 == 1 ? 0.74 : 0.54)
            list.append(
                FireworkParticle(
                    id: idx,
                    angle: baseAngle + jitter,
                    distance: 88 + ringFactor * 82,
                    size: idx % 2 == 0 ? CGFloat(5 + (idx % 4) * 2) : CGFloat(4 + (idx % 3) * 2),
                    isPetal: idx % 2 == 0,
                    colorHex: palette[idx % palette.count],
                    delay: Double(idx % 4) * 0.020,
                    spinSpeed: (idx % 2 == 0 ? 1.0 : -1.0) * (120 + Double((idx * 23) % 80))
                )
            )
        }
        return list
    }()

    private var idleTextColor: Color {
        isDarkSurface ? Color(hex: 0xFBF6E8).opacity(0.84) : inkPrimary.opacity(0.82)
    }

    private var litTextColor: Color {
        if isFinaleStage {
            return Color(hex: 0xB86A08)
        }
        return isDarkSurface ? Color(hex: 0xFFF4CC) : Color(hex: 0xB4690E)
    }

    private func ritualLabel(tracking: CGFloat) -> some View {
        Text(prompt)
            .font(.system(size: 15, weight: .bold, design: .rounded))
            .tracking(tracking)
            .multilineTextAlignment(.center)
            .lineLimit(3)
            .minimumScaleFactor(0.82)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func bezierPoint(from startPos: CGPoint, to target: CGPoint, progress u: Double) -> CGPoint {
        let ctrlX = (startPos.x + target.x) * 0.5 + 44.0
        let ctrlY = max(target.y + 32.0, startPos.y - 48.0)
        let oneMinusU = 1.0 - u
        let x = oneMinusU * oneMinusU * Double(startPos.x) + 2.0 * oneMinusU * u * Double(ctrlX) + u * u * Double(target.x)
        let y = oneMinusU * oneMinusU * Double(startPos.y) + 2.0 * oneMinusU * u * Double(ctrlY) + u * u * Double(target.y)
        return CGPoint(x: x, y: y)
    }

    private struct ParticleState {
        let x: CGFloat
        let y: CGFloat
        let opacity: Double
        let scale: CGFloat
        let degrees: Double
    }

    private func computeParticleState(
        _ p: FireworkParticle,
        finaleT: Double,
        gatherFactor: Double
    ) -> ParticleState {
        let local = max(0.0, finaleT - p.delay)
        // 0.34s 高爆发初速度，与 0ms 咔哒 + 55ms 重击严丝合缝
        let burstProgress = min(1.0, local / 0.34)
        let burstEase = 1.0 - pow(1.0 - burstProgress, 3.0)
        let radial = Double(p.distance) * burstEase * (1.0 - gatherFactor)
        let swirlAngle = p.angle + gatherFactor * 1.45
        let px = CGFloat(cos(swirlAngle) * radial)
        let py = CGFloat(sin(swirlAngle) * radial * 0.78)
        let pOpacity = min(1.0, local / 0.10) * (1.0 - 0.18 * gatherFactor)
        let rawScale = (0.35 + 0.65 * burstEase) * (1.0 - 0.35 * gatherFactor)
        let pScale = CGFloat(max(0.1, rawScale))
        let deg = p.spinSpeed * local + swirlAngle * 57.3
        return ParticleState(x: px, y: py, opacity: pOpacity, scale: pScale, degrees: deg)
    }

    @ViewBuilder
    private func fireworkParticleLayer(finaleT: Double, gatherFactor: Double) -> some View {
        ZStack {
            ForEach(Self.fireworkParticles) { p in
                let st = computeParticleState(p, finaleT: finaleT, gatherFactor: gatherFactor)
                if p.isPetal {
                    Capsule()
                        .fill(Color(hex: p.colorHex))
                        .frame(width: p.size * 1.65, height: p.size * 0.85)
                        .rotationEffect(.degrees(st.degrees))
                        .opacity(st.opacity)
                        .scaleEffect(st.scale)
                        .offset(x: st.x, y: st.y)
                } else {
                    Circle()
                        .fill(Color(hex: p.colorHex))
                        .frame(width: p.size, height: p.size)
                        .shadow(color: Color(hex: p.colorHex).opacity(0.65), radius: 4)
                        .opacity(st.opacity)
                        .scaleEffect(st.scale)
                        .offset(x: st.x, y: st.y)
                }
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func cornerAccentsLayer(finaleT: Double, gatherFactor: Double) -> some View {
        ZStack {
            ForEach(cornerAccents) { item in
                let local = max(0.0, finaleT - item.delay)
                let p = min(1.0, local / 0.34)
                let ease = 1.0 - pow(1.0 - p, 3.0)
                let overshoot = p < 1.0 ? sin(p * .pi) * 0.14 : 0.0
                let breath = sin(local * 3.0 + Double(item.id)) * 0.04
                let scale = max(0.01, CGFloat(0.2 + 0.8 * ease + overshoot + breath) * CGFloat(1.0 - 0.45 * gatherFactor))
                let sway = sin(local * 2.4 + Double(item.id)) * item.swayAmp
                let shrinkOffset = CGFloat(1.0 - gatherFactor)

                Image(item.imageName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: item.size, height: item.size)
                    .opacity(0.90 * min(1.0, local / 0.18) * (1.0 - 0.35 * gatherFactor))
                    .scaleEffect(scale)
                    .rotationEffect(.degrees(item.baseAngle + sway + gatherFactor * 36.0))
                    .offset(x: item.xOffset * shrinkOffset, y: item.yOffset * shrinkOffset)
            }
        }
        .allowsHitTesting(false)
    }

    var body: some View {
        let clamped = max(0.0, min(1.0, chargeProgress))
        let activeProgress = isFinaleStage ? 1.0 : (isCharging ? clamped : 0.0)
        // 经典烟花版按住时文字大小严格保持 1.0 不放大、停在原位；森系花信版维持放大升起
        let baseScale: CGFloat = isFireworkMode
            ? 1.0
            : (isFinaleStage ? 1.56 : (isCharging ? (1.02 + 0.34 * CGFloat(clamped)) : 1.0))
        let tracking: CGFloat = isFireworkMode
            ? 0.0
            : (isFinaleStage ? 0.9 : CGFloat(activeProgress) * 0.65)

        GeometryReader { geo in
            let startPos = CGPoint(
                x: geo.size.width * 0.5,
                y: isFireworkMode
                    ? slotY
                    : (isFinaleStage ? centerY : (isCharging ? (slotY - 52 * CGFloat(clamped)) : slotY))
            )
            let isTimelineActive = isFinaleStage || isConvergingToTree || (isFireworkMode && isCharging)

            TimelineView(.animation(paused: !isTimelineActive)) { timeline in
                let now = timeline.date
                let finaleT = isFinaleStage ? max(0.0, now.timeIntervalSince(finaleStartDate ?? now)) : 0.0
                let chargeT = isCharging ? max(0.0, now.timeIntervalSince(chargeStartDate ?? now)) : 0.0
                let convergeRaw = isConvergingToTree ? min(1.0, max(0.0, now.timeIntervalSince(convergeStartDate ?? now) / 0.56)) : 0.0
                let u = convergeRaw * convergeRaw * (3.0 - 2.0 * convergeRaw)
                let currentPos = isConvergingToTree ? bezierPoint(from: startPos, to: targetPoint, progress: u) : startPos
                let flyScale: CGFloat = isConvergingToTree ? max(0.07, 1.0 - 0.93 * CGFloat(u)) : 1.0
                let flyOpacity: Double = isConvergingToTree ? (u > 0.84 ? max(0.0, 1.0 - (u - 0.84) / 0.16) : 1.0) : 1.0
                let gatherFactor: Double = isConvergingToTree ? min(1.0, u / 0.52) : 0.0
                let glowRadius: CGFloat = isFinaleStage ? (isConvergingToTree ? 120 * (1.0 - 0.45 * CGFloat(gatherFactor)) : stageWidth * 0.48) : 145

                // 经典烟花版：极细腻的 0.6pt 共振微颤，与按住马达震动同频
                let pulseFreq = 16.0 + clamped * 26.0
                let buzzAmp = (isFireworkMode && isCharging) ? CGFloat(0.25 + 0.65 * clamped) : 0.0
                let buzzDx = (isFireworkMode && isCharging) ? CGFloat(sin(chargeT * pulseFreq * 5.7)) * buzzAmp : 0.0
                let buzzDy = (isFireworkMode && isCharging) ? CGFloat(cos(chargeT * pulseFreq * 7.1)) * (buzzAmp * 0.65) : 0.0

                ZStack {
                    if !isFireworkMode {
                        RadialGradient(
                            colors: [
                                Color(hex: 0xFFFDF5).opacity(isFinaleStage ? 0.88 : (isCharging ? 0.18 * activeProgress : 0.0)),
                                Color(hex: 0xFFE699).opacity(isFinaleStage ? 0.46 : (isCharging ? 0.14 * activeProgress : 0.0)),
                                Color(hex: 0xF5C259).opacity(isFinaleStage ? 0.14 : 0.0),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 8,
                            endRadius: glowRadius
                        )
                        .frame(width: stageWidth, height: isFinaleStage ? 220 : 90)
                        .allowsHitTesting(false)
                    }

                    if isFinaleStage {
                        fireworkParticleLayer(finaleT: finaleT, gatherFactor: gatherFactor)
                        cornerAccentsLayer(finaleT: finaleT, gatherFactor: gatherFactor)
                    }

                    // 4. 核心文字主体：春风花瓣版采用「整句温润加深」（无左右刷色、无椭圆圈、无细线，大小严格锁定 1.0）
                    if isFireworkMode {
                        let deepColor = isDarkSurface ? Color(hex: 0xFFF6E0) : Color(hex: 0x164E35)
                        let focusFactor = isCharging ? clamped : 0.0
                        ZStack {
                            ritualLabel(tracking: 0)
                                .foregroundColor(idleTextColor.opacity(0.68 - 0.38 * focusFactor))

                            ritualLabel(tracking: 0)
                                .foregroundColor(deepColor)
                                .opacity(focusFactor)
                        }
                        .frame(maxWidth: min(stageWidth * 0.72, 240))
                    } else {
                        VStack(spacing: 8) {
                            ritualLabel(tracking: tracking)
                                .foregroundColor(idleTextColor)
                                .overlay {
                                    ritualLabel(tracking: tracking)
                                        .foregroundColor(litTextColor)
                                        .mask {
                                            GeometryReader { maskGeo in
                                                let fillRatio = min(1.20, max(0.0, activeProgress * 1.20))
                                                LinearGradient(
                                                    stops: [
                                                        .init(color: .white, location: max(0.0, fillRatio - 0.18)),
                                                        .init(color: .white.opacity(0.35), location: max(0.0, fillRatio - 0.05)),
                                                        .init(color: .clear, location: min(1.0, fillRatio))
                                                    ],
                                                    startPoint: .leading,
                                                    endPoint: .trailing
                                                )
                                                .frame(width: maskGeo.size.width, height: maskGeo.size.height)
                                            }
                                        }
                                }
                                .shadow(
                                    color: isFinaleStage
                                        ? Color(hex: 0xFFE6A3).opacity(0.85)
                                        : ((isDarkSurface ? Color(hex: 0xFFD86B) : Color(hex: 0xE5A93B)).opacity(activeProgress * 0.42)),
                                    radius: isFinaleStage ? 12 : 10,
                                    y: 0
                                )
                                .shadow(
                                    color: isFinaleStage ? Color.white.opacity(0.65) : .clear,
                                    radius: 4,
                                    y: 0
                                )

                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [Color.clear, litTextColor.opacity(0.85), Color.clear],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(0, (isFinaleStage ? 110 : 126) * CGFloat(activeProgress)), height: 1.8)
                                .opacity((isCharging || isFinaleStage) ? 1.0 : 0.0)
                        }
                        .frame(maxWidth: isFinaleStage ? stageWidth * 0.78 : stageWidth * 0.76)
                        .scaleEffect(baseScale)
                    }
                }
                .frame(width: stageWidth, height: 220)
                .scaleEffect(flyScale)
                .opacity(flyOpacity)
                .position(currentPos)
            }
            .animation(.spring(response: 0.34, dampingFraction: 0.78), value: isFinaleStage)
            .animation(.easeOut(duration: 0.16), value: isCharging)
            .onChange(of: isCharging) { charging in
                if charging {
                    chargeStartDate = Date()
                } else {
                    chargeStartDate = nil
                }
            }
            .onChange(of: isFinaleStage) { entered in
                if entered {
                    finaleStartDate = Date()
                }
            }
            .onChange(of: isConvergingToTree) { converging in
                if converging {
                    convergeStartDate = Date()
                }
            }
        }
    }
}

// MARK: - 火漆盖章版（Slide-to-Stamp）无白框直融宣纸手账 + 横向滑动自动落印 + 三段式机械触觉

private struct PullToStampDockView: View {
    let ritualPrompt: String
    let onDragStateChanged: (_ isDragging: Bool, _ progress: Double) -> Void
    let onStamped: () -> Void
    let onTapHint: () -> Void

    @State private var dragOffsetX: CGFloat = 0
    @State private var isDragging: Bool = false
    @State private var lastDetentStep: Int = 0
    @State private var hasStamped: Bool = false
    @State private var stampImpactScale: CGFloat = 1.78
    @State private var stampImpactOpacity: Double = 0.0
    @State private var postStampFrame: Int = 5 // 5 -> 6 -> 7 -> 8
    @State private var shockwaveExpand: Bool = false
    @State private var trackRecoil: Bool = false

    private let trackHeight: CGFloat = 68.0
    private let knobSize: CGFloat = 60.0
    private let totalDetentSteps: Int = 8
    private let mascotFrames = (1...8).map { "StampMascotF\($0)" }

    private func progress(maxSlide: CGFloat) -> Double {
        guard maxSlide > 1 else { return 0 }
        return min(1.0, max(0.0, Double(dragOffsetX / maxSlide)))
    }

    private func activeFrameIndex(for p: Double) -> Int {
        if hasStamped {
            return min(7, max(4, postStampFrame - 1))
        }
        guard isDragging else { return 0 }
        if p < 0.28 { return 1 }
        if p < 0.66 { return 2 }
        return 3
    }

    var body: some View {
        VStack(spacing: 12) {
            // 1. 顶部极简手账引导标（直融宣纸，不套白框）
            HStack(spacing: 5) {
                Image(systemName: hasStamped ? "checkmark.seal.fill" : (isDragging ? "sparkles" : "arrow.right.circle.fill"))
                    .font(.system(size: 10.5, weight: .bold))
                Text(
                    hasStamped
                        ? "已落印发光！"
                        : (isDragging ? "保持动作 · 滑到底自动盖章" : "边做动作 · 右滑小芽盖章发光")
                )
                .font(.system(size: 11, weight: .bold, design: .rounded))
            }
            .foregroundColor(hasStamped ? Color(hex: 0x9A6108) : Color(hex: 0x2D6A4F))
            .padding(.horizontal, 11)
            .padding(.vertical, 3.5)
            .background((hasStamped ? Color(hex: 0xF5B942) : Color(hex: 0x2D6A4F)).opacity(0.11))
            .clipShape(Capsule())

            // 2. 高对比度醒目庆祝行动文字（直印在宣纸上，无白框割裂）
            Text(ritualPrompt)
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundColor(Color(hex: 0x164E35))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .shadow(color: Color.white.opacity(0.65), radius: 2, y: 1)
                .padding(.horizontal, 6)

            // 3. 精致暖金磨砂横向盖章滑轨（高 68pt，紧凑绝不溢出）
            GeometryReader { geo in
                let maxSlide = max(110, geo.size.width - knobSize - 10)
                let p = hasStamped ? 1.0 : progress(maxSlide: maxSlide)
                let frameIdx = activeFrameIndex(for: p)

                ZStack(alignment: .leading) {
                    // 轨道底槽（宣纸暖金半透明磨砂胶囊）
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(hex: 0xEFE2CC).opacity(0.68),
                                    Color(hex: 0xF8EEDB).opacity(0.86)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .overlay(
                            Capsule()
                                .stroke(
                                    (isDragging || hasStamped)
                                        ? Color(hex: 0xD99429).opacity(0.42 + 0.45 * p)
                                        : Color(hex: 0xC8A97E).opacity(0.45),
                                    lineWidth: (isDragging || hasStamped) ? 1.4 : 1.0
                                )
                        )
                        .shadow(
                            color: (isDragging || hasStamped)
                                ? Color(hex: 0xE5A93B).opacity(0.22 * p)
                                : Color(hex: 0x8A6D46).opacity(0.08),
                            radius: (isDragging || hasStamped) ? 10 : 5,
                            y: 2
                        )

                    // 滑动渐进暖金流光填充轨迹
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(hex: 0xF6D383).opacity(0.24),
                                    Color(hex: 0xE5A93B).opacity(0.38 + 0.18 * p)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: min(geo.size.width, max(knobSize + 8, dragOffsetX + knobSize + 8)))
                        .opacity(hasStamped ? 0.55 : (0.20 + 0.80 * p))

                    // 中部极简向右渐隐引导箭头（拖动时平滑淡出）
                    if !hasStamped {
                        HStack(spacing: 4) {
                            ForEach(0..<3, id: \.self) { idx in
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(Color(hex: 0x9A723A).opacity(0.26 + Double(idx) * 0.14))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .opacity(max(0.0, 1.0 - p * 2.2))
                        .allowsHitTesting(false)
                    }

                    // 右侧终点：精致暖金双环火漆落印槽 + 砸落烫金火漆印记
                    HStack {
                        Spacer()
                        ZStack {
                            // 精致暖金外环与内凹槽（告别廉价虚线“印台”）
                            Circle()
                                .fill(Color(hex: 0xF9E9C6).opacity(hasStamped ? 0.65 : (0.35 + 0.40 * p)))
                                .frame(width: 54, height: 54)
                                .overlay(
                                    Circle()
                                        .stroke(
                                            Color(hex: 0xC98A2E).opacity(hasStamped ? 0.85 : (0.35 + 0.55 * p)),
                                            lineWidth: hasStamped ? 1.8 : 1.2
                                        )
                                )
                                .overlay(
                                    Circle()
                                        .stroke(Color.white.opacity(0.70), lineWidth: 0.8)
                                        .padding(3.5)
                                )
                                .scaleEffect(hasStamped ? 1.0 : (1.0 + 0.06 * CGFloat(p)))

                            if !hasStamped {
                                Image(systemName: "seal")
                                    .font(.system(size: 18, weight: .medium))
                                    .foregroundColor(Color(hex: 0xB47924).opacity(0.45 + 0.45 * p))
                            }

                            // 落印冲击波光环 + 8 颗柔光金尘（由中心向外真实绽放消散）
                            if hasStamped {
                                Circle()
                                    .stroke(Color(hex: 0xE5A93B).opacity(shockwaveExpand ? 0.0 : 0.78), lineWidth: 2.2)
                                    .frame(width: shockwaveExpand ? 108 : 44, height: shockwaveExpand ? 108 : 44)

                                ForEach(0..<8, id: \.self) { idx in
                                    let angle = Double(idx) * 45.0
                                    let rad = angle * .pi / 180.0
                                    let dist: CGFloat = shockwaveExpand ? 44 : 10
                                    Circle()
                                        .fill(idx % 2 == 0 ? Color(hex: 0xF5B942) : Color(hex: 0xFFE599))
                                        .frame(width: idx % 2 == 0 ? 5.5 : 4.0, height: idx % 2 == 0 ? 5.5 : 4.0)
                                        .offset(x: cos(rad) * dist, y: sin(rad) * dist)
                                        .opacity(shockwaveExpand ? 0.0 : 0.96)
                                }
                            }

                            // 砸落的烫金火漆花环印记
                            if hasStamped {
                                Image("IllustGoldStampMark")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 56, height: 56)
                                    .rotationEffect(.degrees(-6))
                                    .scaleEffect(stampImpactScale)
                                    .opacity(stampImpactOpacity)
                                    .shadow(color: Color(hex: 0x8F5605).opacity(0.36), radius: 5, y: 2)
                            }
                        }
                        .padding(.trailing, 7)
                    }
                    .allowsHitTesting(false)

                    // 左侧可横向拖动的小芽抱印章滑块（8 帧预加载零闪烁）
                    ZStack {
                        ForEach(0..<8, id: \.self) { idx in
                            Image(mascotFrames[idx])
                                .resizable()
                                .scaledToFit()
                                .opacity(idx == frameIdx ? 1.0 : 0.0)
                        }
                    }
                    .frame(width: knobSize, height: knobSize)
                    .shadow(color: Color.black.opacity(0.10), radius: 4, y: 2)
                    .scaleEffect(hasStamped ? 1.08 : (isDragging ? (1.04 + 0.04 * CGFloat(p)) : 1.0))
                    .rotationEffect(.degrees(isDragging ? Double(p) * 8.0 : 0))
                    .offset(x: 5 + (hasStamped ? max(0, maxSlide - 62) : dragOffsetX), y: hasStamped ? -2 : 0)
                    .contentShape(Rectangle().inset(by: -8))
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                guard !hasStamped else { return }
                                if !isDragging {
                                    isDragging = true
                                }
                                let clampedX = min(maxSlide, max(0, value.translation.width))
                                dragOffsetX = clampedX

                                let currP = progress(maxSlide: maxSlide)
                                onDragStateChanged(true, currP)

                                // 三段式机械触觉第 1 阶段：每跨越 12.5% 触发一次渐强黄铜棘轮刻度微震
                                let currStep = Int(currP * Double(totalDetentSteps))
                                if currStep > lastDetentStep && currStep < totalDetentSteps {
                                    lastDetentStep = currStep
                                    SensoryFeedbackService.shared.playSlideStampDetent(
                                        step: currStep,
                                        totalSteps: totalDetentSteps
                                    )
                                } else if currStep < lastDetentStep {
                                    lastDetentStep = currStep
                                }

                                // 到达终点（>= 94%）立刻自动落印，一气呵成无需松手犹豫
                                if currP >= 0.94 {
                                    triggerAutoStamp(maxSlide: maxSlide)
                                }
                            }
                            .onEnded { value in
                                guard !hasStamped else { return }
                                let moved = hypot(value.translation.width, value.translation.height)
                                isDragging = false
                                lastDetentStep = 0
                                withAnimation(.spring(response: 0.34, dampingFraction: 0.72)) {
                                    dragOffsetX = 0
                                }
                                onDragStateChanged(false, 0)
                                if moved < 8 {
                                    onTapHint()
                                }
                            }
                    )
                }
            }
            .frame(height: trackHeight)
            .scaleEffect(trackRecoil ? 0.968 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.52), value: trackRecoil)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
        .onDisappear {
            SensoryFeedbackService.shared.stopPullStampTension()
        }
    }

    private func triggerAutoStamp(maxSlide: CGFloat) {
        guard !hasStamped else { return }
        hasStamped = true
        isDragging = false
        dragOffsetX = maxSlide

        // 轨道轻微物理下沉回弹 + 烫金火漆砸落 + 金尘冲击波
        trackRecoil = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.10) {
            trackRecoil = false
        }

        withAnimation(.spring(response: 0.22, dampingFraction: 0.54)) {
            stampImpactScale = 1.0
            stampImpactOpacity = 1.0
        }
        shockwaveExpand = false
        DispatchQueue.main.async {
            withAnimation(.easeOut(duration: 0.52)) {
                shockwaveExpand = true
            }
        }

        // 小芽轻盈后退半步并播放 5 -> 6 -> 7 -> 8 欢呼关键帧
        postStampFrame = 5
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) { postStampFrame = 6 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { postStampFrame = 7 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) { postStampFrame = 8 }

        onStamped()
    }
}
