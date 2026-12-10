import SwiftUI
import UIKit

/// 1B+ 莫兰迪干笔水粉终极分层庆祝弹窗（L2 完整海报 / L3 里程碑盛典 / Replay 历史重温）
/// 严格对齐 web_preview_studio/src/views/CelebrationModalView.tsx 全部视觉、交互与无障碍规范
struct CelebrationPosterView: View {
    let payload: CelebrationPayload
    var treeTargetPoint: CGPoint? = nil
    let onDismiss: () -> Void
    var onChargedDismiss: (() -> Void)? = nil
    var onFireworkBurst: (() -> Void)? = nil

    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var currentQuote: String = ""
    @State private var currentJoke: String = ""
    @State private var currentFortune: MicroFortuneSlip? = nil
    @State private var seenFortuneIds: [String] = []
    @State private var contentKind: CelebrationContentKind = .praise
    @State private var jokeRevealed: Bool = false
    @State private var inlineTip: String? = nil

    // 滑印 / 共振状态
    @State private var slideProgress: CGFloat = 0
    @State private var isDraggingSlide: Bool = false
    @State private var dragStartedOnKnob: Bool = false
    @State private var isAutoSliding: Bool = false
    @State private var hasStamped: Bool = false
    @State private var lastDetentStep: Int = -1
    @State private var burstTriggerId: Int = 0

    // 保存与分享状态
    @State private var isSavingPoster: Bool = false
    @State private var sharePosterItem: SharePosterItem? = nil
    @State private var appearScale: CGFloat = 0.92
    @State private var appearOpacity: Double = 0

    private let knobSize: CGFloat = 58
    private let trackPadLeft: CGFloat = 5
    private let slotSize: CGFloat = 54
    private let trackPadRight: CGFloat = 6

    private var isReplay: Bool { payload.tier == .replay }
    private var isMilestone: Bool { payload.tier == .l3 && (payload.milestoneTag?.isEmpty == false) }
    private var isWaxStampLayout: Bool { appState.celebrationLayoutStyle == .waxStamp }

    /// 实时生效选中皮肤（含火漆布局下的 5 套 1B+ 卡面：晨光山丘 / 深森月夜 / 暖杏花环或火漆棉纸 / 暖阳山谷）
    private var resolvedCardStyle: EditorialCardStyleSpec {
        let idx = payload.fixedCardStyleIndex ?? max(0, min(3, appState.fixedCelebrationStyleIndex))
        let base = EditorialCardStyleSpec.allCases[idx % EditorialCardStyleSpec.allCases.count]
        return base
    }

    private var useClassicWaxLinen: Bool {
        isWaxStampLayout && resolvedCardStyle == .blossomWreath
    }

    private var forceDarkPaperInDarkMode: Bool {
        colorScheme == .dark && (useClassicWaxLinen || (payload.fixedCardStyleIndex == nil && !resolvedCardStyle.isDark))
    }

    private var isDarkCard: Bool {
        forceDarkPaperInDarkMode || (!useClassicWaxLinen && resolvedCardStyle.isDark)
    }

    private var needsNightLampShield: Bool {
        colorScheme == .dark && !isDarkCard
    }

    private var cardBgAsset: String {
        if forceDarkPaperInDarkMode {
            return "CanopyWelcomePaperDark"
        }
        return useClassicWaxLinen ? "CanopyCardWaxLinen" : resolvedCardStyle.bgAsset
    }

    private var cardBaseColor: Color {
        if forceDarkPaperInDarkMode {
            return Color(hex: 0x101E17)
        }
        return useClassicWaxLinen ? Color(hex: 0xFAF6EE) : resolvedCardStyle.canvasBaseColor
    }

    private var inkPrimary: Color {
        if forceDarkPaperInDarkMode {
            return Color(hex: 0xEFF5F0)
        }
        if useClassicWaxLinen {
            return needsNightLampShield ? Color(hex: 0x243D30) : Color(hex: 0x1D3F30)
        }
        return resolvedCardStyle.inkPrimary
    }

    private var inkSecondary: Color {
        if forceDarkPaperInDarkMode {
            return Color(hex: 0xC6D8CD)
        }
        if useClassicWaxLinen {
            return needsNightLampShield ? Color(hex: 0x5E4937) : Color(hex: 0x6B513E)
        }
        return resolvedCardStyle.inkSecondary
    }

    private var cardBorderColor: Color {
        if forceDarkPaperInDarkMode {
            return Color(hex: 0x9AD6B6).opacity(0.24)
        }
        if useClassicWaxLinen {
            return needsNightLampShield ? Color(hex: 0xDAC6A5).opacity(0.42) : Color(hex: 0xE6D8C3)
        }
        return resolvedCardStyle.borderColor
    }

    private var microActionText: String {
        appState.pickCelebrationRitual(seed: payload.id)
    }

    var body: some View {
        ZStack {
            // 柔和遮罩（点外部仅收起卡片，绝不撤销已 0ms 落库的任务）
            (colorScheme == .dark ? Color(hex: 0x050B08).opacity(0.72) : Color(hex: 0x08120D).opacity(0.48))
                .ignoresSafeArea()
                .onTapGesture {
                    SensoryFeedbackService.shared.lightTap()
                    onDismiss()
                }

            if !reduceMotion {
                FloatingPollenMistCanvas(isDarkCard: isDarkCard)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            if burstTriggerId > 0 && !reduceMotion {
                BotanicalPetalDewBurstLayer(burstId: burstTriggerId, isGrand: true)
                    .ignoresSafeArea()
            }

            posterCardView(forExport: false)
                .frame(maxWidth: 336)
                .padding(.horizontal, 18)
                .scaleEffect(reduceMotion ? 1.0 : appearScale)
                .opacity(appearOpacity)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("ui_snapshot_ready_celebration")
        }
        .onAppear {
            currentQuote = payload.quote
            currentJoke = payload.jokeQuote ?? CelebrationLibrary.coldJokes[0]
            let initialFortune = payload.fortuneSlip ?? CelebrationLibrary.drawFortuneSlip(totalCount: max(1, payload.stepNumberToday))
            currentFortune = initialFortune
            seenFortuneIds = [initialFortune.id]
            contentKind = payload.contentKind
            jokeRevealed = false

            if reduceMotion {
                appearScale = 1.0
                appearOpacity = 1.0
            } else {
                withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                    appearScale = 1.0
                    appearOpacity = 1.0
                }
            }
        }
        .sheet(item: $sharePosterItem) { item in
            CelebrationShareSheet(image: item.image)
        }
    }

    // MARK: - 卡片主体（前台与导出共享同一真相源，彻底根治导出变脸 Bug）

    @ViewBuilder
    private func posterCardView(forExport: Bool) -> some View {
        VStack(spacing: 0) {
            Spacer().frame(height: isMilestone ? 26 : (isWaxStampLayout ? 28 : 32))

            if isMilestone, let label = payload.milestoneTag {
                milestoneRibbon(label: label)
                    .padding(.bottom, 10)
            }

            Image("CanopyCrestSproutBranch")
                .resizable()
                .scaledToFit()
                .frame(width: 62, height: 42)
                .shadow(
                    color: isDarkCard ? Color(hex: 0xF2E2BC).opacity(0.24) : Color(hex: 0x224836).opacity(0.10),
                    radius: 6, y: 3
                )
                .padding(.bottom, 10)

            stepBadgePill
                .padding(.bottom, 12)

            Text(payload.actionTitle)
                .font(.system(size: 21, weight: .heavy, design: .rounded))
                .foregroundColor(inkPrimary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .padding(.horizontal, 6)

            contentAreaView(forExport: forExport)
                .padding(.top, 12)

            Spacer().frame(height: 24)

            if let tip = inlineTip, !forExport {
                Text(tip)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(isDarkCard ? Color(hex: 0xF2E2BC) : Color(hex: 0x1B5E42))
                    .padding(.bottom, 6)
                    .transition(.opacity)
            }

            if forExport {
                exportFooterStamp
            } else {
                interactiveRitualArea
                bottomActionRow
                    .padding(.top, 10)
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 380)
        .background {
            ZStack {
                cardBaseColor

                Image(cardBgAsset)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .clipped()
                    .brightness(needsNightLampShield && !forExport ? -0.14 : 0)
                    .saturation(needsNightLampShield && !forExport ? 0.90 : 1.0)
                    .allowsHitTesting(false)

                if needsNightLampShield && !forExport {
                    RadialGradient(
                        colors: [
                            Color(hex: 0xF2E0C0).opacity(0.08),
                            Color(hex: 0x1C221C).opacity(0.22)
                        ],
                        center: UnitPoint(x: 0.5, y: 0.24),
                        startRadius: 20,
                        endRadius: 340
                    )
                    .allowsHitTesting(false)
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            if !forExport {
                closeButton
                    .padding(.top, 14)
                    .padding(.trailing, 14)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(cardBorderColor, lineWidth: 1.2)
        )
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.56 : 0.24),
            radius: 26, y: 14
        )
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - 顶部丝带、徽章与关闭钮

    private func milestoneRibbon(label: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: "rosette")
                .font(.system(size: 11.5, weight: .bold))
            Text(label)
                .font(.system(size: 11.5, weight: .bold))
        }
        .foregroundColor(isDarkCard ? Color(hex: 0xFCE8B4) : Color(hex: 0x7A4814))
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(
                    isDarkCard
                        ? LinearGradient(colors: [Color(hex: 0x6A4E1F).opacity(0.90), Color(hex: 0x4A3614).opacity(0.92)], startPoint: .leading, endPoint: .trailing)
                        : LinearGradient(colors: [Color(hex: 0xFBF0D2), Color(hex: 0xF3DCA5)], startPoint: .leading, endPoint: .trailing)
                )
        )
        .overlay(
            Capsule()
                .stroke(isDarkCard ? Color(hex: 0xF5D284).opacity(0.65) : Color(hex: 0xD6A64E).opacity(0.65), lineWidth: 1)
        )
    }

    private var stepBadgePill: some View {
        HStack(spacing: 6) {
            Text(payload.badgeTitle)
            Text("·")
            Text(isReplay ? "第 \(payload.stepNumberToday) 步重温" : "今日第 \(payload.stepNumberToday) 步")
                .monospacedDigit()
        }
        .font(.system(size: 11.5, weight: .bold))
        .foregroundColor(inkSecondary)
        .padding(.horizontal, 12)
        .padding(.vertical, 4.5)
        .background(
            Capsule()
                .fill(isDarkCard ? Color(hex: 0xFAF4E5).opacity(0.12) : Color(hex: 0x2D6A4F).opacity(0.08))
        )
        .overlay(
            Capsule()
                .stroke(isDarkCard ? Color(hex: 0xE8CA90).opacity(0.34) : Color(hex: 0xB8AE9A).opacity(0.55), lineWidth: 0.9)
        )
    }

    private var closeButton: some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            onDismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 12.5, weight: .bold))
                .foregroundColor(inkSecondary)
                .frame(width: 30, height: 30)
                .background(
                    Circle()
                        .fill(isDarkCard ? Color(hex: 0x122620).opacity(0.74) : Color(hex: 0xFAF6EE).opacity(0.86))
                )
                .overlay(Circle().stroke(cardBorderColor, lineWidth: 0.9))
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.92))
        .accessibilityLabel("收起庆祝卡")
        .accessibilityHint("本次完成已安全保存，关闭卡片不会撤销任务")
    }

    // MARK: - 夸夸 / 今日松弛签 / 轻松一笑（点击揭底）

    @ViewBuilder
    private func contentAreaView(forExport: Bool) -> some View {
        switch contentKind {
        case .praise:
            Text(currentQuote)
                .font(.system(size: 14.5, weight: .medium))
                .foregroundColor(inkSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(5)
                .padding(.horizontal, 6)
                .contentShape(Rectangle())
                .onTapGesture {
                    guard !forExport else { return }
                    drawNextContent()
                }

        case .fortune:
            if let slip = currentFortune {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(slip.signTitle)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(inkPrimary)
                        Spacer()
                        Text("今日松弛签")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(inkSecondary)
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
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(isDarkCard ? Color(hex: 0x10201A).opacity(0.54) : Color(hex: 0xFFFCF6).opacity(0.76))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(cardBorderColor, lineWidth: 1)
                )
            }

        case .joke:
            let parts = CelebrationLibrary.splitColdJoke(currentJoke)
            VStack(spacing: 8) {
                Text(parts.setup)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(inkPrimary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3.5)

                if let punchline = parts.punchline {
                    if jokeRevealed || forExport {
                        Divider()
                            .overlay(cardBorderColor)
                        Text(punchline)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(inkSecondary)
                            .multilineTextAlignment(.center)
                            .lineSpacing(3.5)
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
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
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
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isDarkCard ? Color(hex: 0x10201A).opacity(0.54) : Color(hex: 0xFFFCF6).opacity(0.76))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(cardBorderColor, lineWidth: 1)
            )
        }
    }

    // MARK: - 底部仪式交互区（火漆滑印 / 0.72s 按住共振）

    @ViewBuilder
    private var interactiveRitualArea: some View {
        if isWaxStampLayout {
            VStack(spacing: 11) {
                if !microActionText.isEmpty {
                    Text(microActionText)
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(inkPrimary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                }
                waxStampSliderTrack
            }
        } else {
            VStack(spacing: 11) {
                if !microActionText.isEmpty {
                    Text(microActionText)
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(inkPrimary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                }
                ChargeToShineButton(
                    label: "按住共振",
                    chargingLabel: "正在共振...",
                    completedLabel: "已记下此刻",
                    allowQuickTapClose: false,
                    accentColor: resolvedCardStyle.buttonAccent,
                    secondaryAccentColor: resolvedCardStyle.buttonSecondaryAccent,
                    borderColor: resolvedCardStyle.buttonBorder,
                    textColor: resolvedCardStyle.buttonTextColor,
                    chargingTextColor: resolvedCardStyle.buttonTextColor,
                    onCharged: {
                        completeRitualWithSensory(isWaxStamp: false)
                    },
                    onShortPressHint: {
                        showInlineTip("按住按钮约 0.7 秒，配上面微动作静静感受此刻")
                    }
                )
                .frame(width: 158)
            }
            .padding(appState.celebrationLayoutStyle == .classicFirework ? 13 : 0)
            .background(
                Group {
                    if appState.celebrationLayoutStyle == .classicFirework {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(isDarkCard ? Color(hex: 0x122620).opacity(0.58) : Color.white.opacity(0.78))
                            .overlay(
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .stroke(cardBorderColor, lineWidth: 1)
                            )
                    }
                }
            )
        }
    }

    /// 精准测量 trackWidth 的翡翠火漆滑轨（彻底修复 62pt 倒退穿帮 + 落印槽支持点击自动滑印与 VoiceOver）
    private var waxStampSliderTrack: some View {
        GeometryReader { geo in
            let trackW = max(180, geo.size.width)
            let maxSlide = max(80, trackW - trackPadRight - slotSize * 0.5 - (trackPadLeft + knobSize * 0.5))
            let knobOffsetX = slideProgress * maxSlide
            let fillWidth = min(trackW, trackPadLeft + knobSize + knobOffsetX)

            ZStack(alignment: .leading) {
                // 滑轨底槽
                Capsule()
                    .fill(
                        isDarkCard
                            ? LinearGradient(colors: [Color(hex: 0x10201A).opacity(0.80), Color(hex: 0x1C3228).opacity(0.90)], startPoint: .leading, endPoint: .trailing)
                            : (needsNightLampShield
                                ? LinearGradient(colors: [Color(hex: 0xD6CAB6).opacity(0.76), Color(hex: 0xE2D6C2).opacity(0.86)], startPoint: .leading, endPoint: .trailing)
                                : LinearGradient(colors: [Color(hex: 0xEFE5D2).opacity(0.78), Color(hex: 0xF8F0E0).opacity(0.92)], startPoint: .leading, endPoint: .trailing))
                    )

                // 暖金跟手进度拖尾
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0xE8C786).opacity(0.24), Color(hex: 0xD4A44A).opacity(0.42)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: fillWidth)
                    .opacity(hasStamped ? 0.65 : (0.22 + 0.78 * Double(slideProgress)))

                // 中央方向轻指引
                if !hasStamped {
                    HStack(spacing: 4) {
                        ForEach(0..<3, id: \.self) { idx in
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(
                                    isDarkCard
                                        ? Color(hex: 0xF2DAA6).opacity(0.38 + Double(idx) * 0.16)
                                        : Color(hex: 0x9A723A).opacity(0.28 + Double(idx) * 0.16)
                                )
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .opacity(max(0, 1.0 - Double(slideProgress) * 2.2))
                    .allowsHitTesting(false)
                }

                // 右侧落印槽（移除 allowsHitTesting(false)，支持轻点触发平滑自动滑印与 VoiceOver 操作）
                HStack {
                    Spacer()
                    Button {
                        triggerSmoothAutoSlide()
                    } label: {
                        ZStack {
                            Circle()
                                .fill(
                                    isDarkCard
                                        ? Color(hex: 0xF5DEAC).opacity(hasStamped ? 0.24 : (0.12 + 0.16 * Double(slideProgress)))
                                        : Color(hex: 0xF9EBCC).opacity(hasStamped ? 0.80 : (0.38 + 0.40 * Double(slideProgress)))
                                )
                                .overlay(
                                    Circle()
                                        .stroke(Color(hex: 0xDAB060).opacity(hasStamped ? 0.88 : (0.46 + 0.40 * Double(slideProgress))), lineWidth: 1.2)
                                )

                            if hasStamped {
                                Image("CanopyWaxMarkStamped")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 48, height: 48)
                                    .rotationEffect(.degrees(-6))
                                    .transition(.scale(scale: 0.78).combined(with: .opacity))
                            } else {
                                Image(systemName: "leaf")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundColor(isDarkCard ? Color(hex: 0xF2D89E).opacity(0.82) : Color(hex: 0xB0782A).opacity(0.75))
                            }
                        }
                        .frame(width: slotSize, height: slotSize)
                    }
                    .buttonStyle(.plain)
                    .disabled(hasStamped || isAutoSliding)
                    .padding(.trailing, trackPadRight)
                    .accessibilityLabel(hasStamped ? "已完成火漆落印" : "点击自动盖印")
                    .accessibilityHint("轻点此处或向右拖动左侧翡翠火漆印完成盖章")
                }

                // 左侧翡翠火漆印滑块（滑抵落印槽中心后优雅交棒淡隐）
                Image("CanopyWaxSealLeaf")
                    .resizable()
                    .scaledToFit()
                    .frame(width: knobSize, height: knobSize)
                    .rotationEffect(.degrees(Double(slideProgress) * 22.0))
                    .scaleEffect(hasStamped ? 0.86 : (isDraggingSlide ? 1.04 : 1.0))
                    .opacity(hasStamped ? 0 : 1)
                    .shadow(color: Color(hex: 0x183426).opacity(0.20), radius: 5, y: 2.5)
                    .padding(.leading, trackPadLeft)
                    .offset(x: knobOffsetX)
                    .allowsHitTesting(false)
            }
            .frame(height: 66)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(
                        (isDraggingSlide || hasStamped || isAutoSliding)
                            ? Color(hex: 0xDAB060).opacity(0.84)
                            : (isDarkCard ? Color(hex: 0xE8CA90).opacity(0.42) : Color(hex: 0xC6AA7E).opacity(0.50)),
                        lineWidth: 1.2
                    )
            )
            .contentShape(Capsule())
            .gesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { value in
                        guard !hasStamped, !isAutoSliding else { return }
                        if !isDraggingSlide {
                            // 仅当手势起于左侧火漆滑块热区时才进入拖拽，防止误劫持右侧落印槽轻点与中段瞬移
                            guard value.startLocation.x <= trackPadLeft + knobSize + 36 else { return }
                            dragStartedOnKnob = true
                            isDraggingSlide = true
                        }
                        guard dragStartedOnKnob else { return }
                        let rawX = value.location.x - trackPadLeft - knobSize * 0.5
                        let clamped = min(maxSlide, max(0, rawX))
                        let p = clamped / maxSlide
                        slideProgress = p

                        let step = Int(p * 10)
                        if step != lastDetentStep {
                            lastDetentStep = step
                            SensoryFeedbackService.shared.playSlideStampDetent(step: step, totalSteps: 10)
                        }
                        if p >= 0.92 {
                            finalizeWaxStamp()
                        }
                    }
                    .onEnded { _ in
                        let wasDragging = dragStartedOnKnob
                        dragStartedOnKnob = false
                        guard wasDragging, !hasStamped, !isAutoSliding else { return }
                        isDraggingSlide = false
                        lastDetentStep = -1
                        if slideProgress < 0.08 {
                            showInlineTip("向右滑到底，或轻点右侧落印槽自动滑印")
                        }
                        withAnimation(reduceMotion ? .none : .spring(response: 0.32, dampingFraction: 0.78)) {
                            slideProgress = 0
                        }
                    }
            )
        }
        .frame(height: 66)
    }

    private var exportFooterStamp: some View {
        HStack(spacing: 8) {
            Image("CanopyWaxMarkStamped")
                .resizable()
                .scaledToFit()
                .frame(width: 38, height: 38)
                .rotationEffect(.degrees(-6))
            VStack(alignment: .leading, spacing: 2) {
                Text("微步 · 温柔印记")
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

    private var bottomActionRow: some View {
        HStack(spacing: 18) {
            Button {
                SensoryFeedbackService.shared.lightTap()
                drawNextContent()
            } label: {
                Label("换一句", systemImage: "feather")
                    .font(.system(size: 11.5, weight: .semibold))
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))

            Button {
                SensoryFeedbackService.shared.lightTap()
                savePosterToAlbum()
            } label: {
                Label(isSavingPoster ? "保存中" : "存海报", systemImage: "arrow.down.circle")
                    .font(.system(size: 11.5, weight: .semibold))
            }
            .disabled(isSavingPoster)
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))

            Button {
                SensoryFeedbackService.shared.lightTap()
                prepareSharePoster()
            } label: {
                Label("分享", systemImage: "paperplane")
                    .font(.system(size: 11.5, weight: .semibold))
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
        }
        .foregroundColor(inkSecondary)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(
                    isDarkCard
                        ? Color(hex: 0x122620).opacity(0.56)
                        : (!isWaxStampLayout ? Color(hex: 0xFDF8F2).opacity(0.84) : Color.clear)
                )
        )
    }

    // MARK: - 交互逻辑

    private func triggerSmoothAutoSlide() {
        guard !hasStamped, !isAutoSliding else { return }
        if reduceMotion {
            finalizeWaxStamp()
            return
        }
        isAutoSliding = true
        withAnimation(.easeOut(duration: 0.34)) {
            slideProgress = 1.0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) {
            finalizeWaxStamp()
        }
    }

    private func finalizeWaxStamp() {
        guard !hasStamped else { return }
        isDraggingSlide = false
        isAutoSliding = false
        withAnimation(reduceMotion ? .none : .spring(response: 0.28, dampingFraction: 0.72)) {
            slideProgress = 1.0
            hasStamped = true
        }
        completeRitualWithSensory(isWaxStamp: true)
    }

    private func completeRitualWithSensory(isWaxStamp: Bool) {
        if isWaxStamp {
            SensoryFeedbackService.shared.stampImpactConfirm(soundEnabled: appState.soundEnabled, soundPack: appState.soundPack)
        } else {
            SensoryFeedbackService.shared.celebrateGrand(soundEnabled: appState.soundEnabled, soundPack: appState.soundPack)
        }

        burstTriggerId += 1
        onFireworkBurst?()
        appState.confirmCelebrationStamp(
            linkedShineRecordIds: payload.linkedShineRecordIds,
            isReplay: isReplay
        )

        if isReplay {
            showInlineTip("已重温这一刻的暖意")
        }

        let delay: Double = reduceMotion ? 0.36 : (isReplay ? 1.05 : 0.88)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            if let onChargedDismiss {
                onChargedDismiss()
            } else {
                onDismiss()
            }
        }
    }

    private func drawNextContent() {
        jokeRevealed = false
        Task { @MainActor in
            switch contentKind {
            case .praise:
                let next = await appState.pickNextRainbowQuote()
                withAnimation(reduceMotion ? .none : .easeInOut(duration: 0.18)) {
                    currentQuote = next
                }
            case .fortune:
                let next = CelebrationLibrary.drawFortuneSlip(
                    totalCount: max(1, payload.stepNumberToday + seenFortuneIds.count),
                    recentIds: seenFortuneIds
                )
                seenFortuneIds.append(next.id)
                if seenFortuneIds.count > 8 {
                    seenFortuneIds = Array(seenFortuneIds.suffix(8))
                }
                withAnimation(reduceMotion ? .none : .easeInOut(duration: 0.18)) {
                    currentFortune = next
                }
            case .joke:
                let next = await appState.pickNextColdJokeQuote()
                withAnimation(reduceMotion ? .none : .easeInOut(duration: 0.18)) {
                    currentJoke = next
                }
            }
        }
    }

    private func showInlineTip(_ text: String) {
        withAnimation(.easeInOut(duration: 0.2)) {
            inlineTip = text
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            if inlineTip == text {
                withAnimation(.easeOut(duration: 0.2)) {
                    inlineTip = nil
                }
            }
        }
    }

    @MainActor
    private func renderExportPosterImage() -> UIImage? {
        let exportView = posterCardView(forExport: true)
            .frame(width: 360)
            .padding(20)
            .background(cardBaseColor)
            .environmentObject(appState)
        let renderer = ImageRenderer(content: exportView)
        renderer.scale = UIScreen.main.scale
        return renderer.uiImage
    }

    private func savePosterToAlbum() {
        guard !isSavingPoster else { return }
        isSavingPoster = true
        if let image = renderExportPosterImage() {
            UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
            showInlineTip("海报已保存到系统相册")
        } else {
            showInlineTip("海报生成失败，请重试")
        }
        isSavingPoster = false
    }

    private func prepareSharePoster() {
        if let image = renderExportPosterImage() {
            sharePosterItem = SharePosterItem(image: image)
        } else {
            showInlineTip("海报准备失败，请重试")
        }
    }
}

/// 4 套 1B+ 莫兰迪庆祝卡视觉配置（含火漆棉纸卡协同）
private enum EditorialCardStyleSpec: Int, CaseIterable {
    case morningSprout = 0   // 晨光山丘
    case starryNight = 1     // 深森月夜
    case blossomWreath = 2   // 暖杏花环（火漆布局自动采用火漆棉纸卡）
    case classicAstro = 3    // 暖阳山谷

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

/// 轻柔漂浮花粉微尘背景（替代旧星芒层，纯圆润柔光微尘）
private struct FloatingPollenMistCanvas: View {
    let isDarkCard: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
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
