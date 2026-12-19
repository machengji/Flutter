import SwiftUI

/// 首页无界森系卷首抬头 + 小圆雀轻陪伴流
/// - 彻底去除厚重灰色长条底盒，将问候标题、艺术天气微胶囊、暖金夸夸章、倾诉入口与小圆雀轻语自然浮融于画卷之上
/// - 点击小圆雀可挥翅弹跳 + 局部花瓣微粒子撒花 + 轮换雷达陪伴语 / 昨日真实高光回放（严格零兜底，绝不伪造）
struct BirdCompanionWhisperBar: View {
    @EnvironmentObject private var appState: AppState
    var onOpenVenting: () -> Void
    var onCelebrateSelf: () -> Void = {}
    var headerGreeting: String? = nil
    var onTapScene: (() -> Void)? = nil

    @State private var lineIndex: Int = 0
    @State private var burstCount: Int = 0
    @State private var wingBounce: Bool = false
    @State private var showMoodQuickStrip: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }

    private struct GreetingLine {
        let tag: String?
        let text: String
        let isAi: Bool
    }

    private var activeRadar: BirdMoodRadarSnapshot {
        appState.birdMoodRadar ?? appState.buildLocalBirdRadarSnapshot()
    }

    private var manualEmotion: SmartEmotionCheckIn? {
        appState.activeManualSmartCheckIn
    }

    private var isRestMoodWindow: Bool {
        if manualEmotion == .sad || manualEmotion == .tired {
            return true
        }
        if manualEmotion == nil {
            return appState.dailyEnergyLevel == .low
                || activeRadar.pose == .tea
                || activeRadar.pose == .nap
                || activeRadar.pose == .breathe
        }
        return false
    }

    private var yesterdayHighlight: ShineRecord? {
        appState.yesterdayRealHighlightRecord()
    }

    private var joyGreetingLines: [GreetingLine] {
        var lines: [GreetingLine] = []

        if let manual = manualEmotion {
            lines.append(GreetingLine(tag: manual.weatherLabel, text: manual.validationWeightLine, isAi: false))
            if isRestMoodWindow {
                lines.append(GreetingLine(tag: manual.weatherLabel, text: manual.weatherFlowLine, isAi: false))
            }
            if activeRadar.source == .aiPerception {
                lines.append(GreetingLine(tag: activeRadar.statusLabel, text: activeRadar.whisper, isAi: true))
            }
        } else {
            lines.append(GreetingLine(
                tag: activeRadar.statusLabel,
                text: activeRadar.whisper,
                isAi: activeRadar.source == .aiPerception
            ))
        }

        if let rec = yesterdayHighlight {
            lines.append(GreetingLine(tag: "昨天完成", text: "昨天做成了「\(rec.title)」", isAi: false))
        }
        if appState.todayShineSteps > 0 {
            lines.append(GreetingLine(tag: "今天已完成", text: "今天已完成 \(appState.todayShineSteps) 步", isAi: false))
        }

        if isRestMoodWindow {
            lines.append(GreetingLine(tag: nil, text: "慢一点也没关系，先照顾好自己", isAi: false))
        } else {
            lines.append(GreetingLine(tag: nil, text: "今天按自己节奏来就好", isAi: false))
            if manualEmotion == nil || manualEmotion?.isPositive == true {
                lines.append(GreetingLine(tag: nil, text: "开心时也可以随时夸夸自己", isAi: false))
            }
            lines.append(GreetingLine(tag: nil, text: "能照顾好自己就很棒", isAi: false))
        }

        return lines
    }

    private var currentLine: GreetingLine {
        let lines = joyGreetingLines
        guard !lines.isEmpty else {
            return GreetingLine(
                tag: activeRadar.statusLabel,
                text: activeRadar.whisper,
                isAi: activeRadar.source == .aiPerception
            )
        }
        return lines[lineIndex % lines.count]
    }

    private var birdPerf: CanopyBirdPerformance {
        if manualEmotion == .joyful { return .cheerClap }
        if manualEmotion == .sad { return .teaSip }
        if manualEmotion == .tired { return .leafNap }
        if wingBounce { return .welcomeWave }
        if activeRadar.pose == .tea || activeRadar.pose == .nap || activeRadar.pose == .breathe {
            return CanopyBirdPerformance.fromIllustrationAsset(activeRadar.pose.assetName) ?? .teaSip
        }
        if appState.todayShineSteps > 0 { return .cheerClap }
        return CanopyBirdPerformance.fromIllustrationAsset(activeRadar.pose.assetName) ?? .welcomeWave
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let greeting = headerGreeting, !greeting.isEmpty {
                HStack(alignment: .center, spacing: 8) {
                    Text(greeting)
                        .font(.system(size: 21, weight: .heavy, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.80)
                        .shadow(color: BotanicalTheme.canvas.opacity(0.68), radius: 8, x: 0, y: 1)
                        .onTapGesture {
                            if let onTapScene {
                                SensoryFeedbackService.shared.selection()
                                onTapScene()
                            }
                        }

                    Spacer(minLength: 4)

                    rightQuickActionCluster
                }
                .padding(.top, 2)

                whisperFlowButton
            } else {
                HStack(alignment: .center, spacing: 8) {
                    whisperFlowButton
                    rightQuickActionCluster
                }
            }

            if showMoodQuickStrip {
                moodWeatherQuickStrip
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 2)
        .padding(.bottom, 2)
        .onChange(of: appState.activeManualSmartCheckIn) { _ in
            lineIndex = 0
        }
    }

    // MARK: - 无框小圆雀轻语流（舒展宽视野，零厚重底盒）

    private var whisperFlowButton: some View {
        Button {
            triggerBirdJoyWave()
        } label: {
            HStack(alignment: .center, spacing: 9) {
                ZStack {
                    Circle()
                        .fill(BotanicalTheme.primarySoft.opacity(isDark ? 0.72 : 0.92))
                        .frame(width: 34, height: 34)
                        .overlay(
                            Circle()
                                .stroke(BotanicalTheme.border.opacity(0.7), lineWidth: 0.7)
                        )

                    LivingCanopyBirdView(
                        performance: birdPerf,
                        size: 31,
                        isStaticExport: false,
                        enableTickleEgg: false,
                        showGroundShadow: false
                    )
                    .scaleEffect(wingBounce ? 1.12 : 1.0)
                    .rotationEffect(.degrees(wingBounce ? -7 : 0))

                    if burstCount > 0 && !reduceMotion {
                        JoyWelcomeSparkleBurst(trigger: burstCount)
                            .allowsHitTesting(false)
                    }
                }
                .frame(width: 36, height: 36)

                VStack(alignment: .leading, spacing: 2) {
                    if currentLine.tag != nil || currentLine.isAi {
                        HStack(spacing: 5) {
                            if let tag = currentLine.tag {
                                Text(tag)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(
                                        tag == "昨天完成"
                                            ? BotanicalTheme.warmInk
                                            : BotanicalTheme.primaryDark
                                    )
                                    .lineLimit(1)
                            }
                            if currentLine.isAi {
                                Text("AI")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(BotanicalTheme.warmInk)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 0.5)
                                    .background(BotanicalTheme.signalSoft)
                                    .clipShape(Capsule())
                            }
                        }
                    }

                    Text(currentLine.text)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textPrimary.opacity(0.90))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.985))
        .accessibilityLabel("轻点小圆雀挥翅互动并换一句陪伴语")
    }

    // MARK: - 右侧轻态微操作组（艺术天气图标 + 暖金夸夸 + 倾诉）

    private var rightQuickActionCluster: some View {
        let iconEmotion = manualEmotion ?? .calm
        let isMoodHighlighted = showMoodQuickStrip || manualEmotion != nil

        return HStack(spacing: 5) {
            Button {
                SensoryFeedbackService.shared.selection()
                withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                    showMoodQuickStrip.toggle()
                }
            } label: {
                HStack(spacing: 4) {
                    BotanicalMoodIconView(emotion: iconEmotion, size: 17, showBackdrop: false)
                    Text(manualEmotion?.shortTitle ?? "心情")
                        .font(.system(size: 11.5, weight: .bold))
                        .lineLimit(1)
                }
                .foregroundColor(
                    isMoodHighlighted
                        ? BotanicalTheme.primaryDark
                        : BotanicalTheme.textPrimary.opacity(0.88)
                )
                .padding(.horizontal, 9)
                .frame(height: 30)
                .background(
                    isMoodHighlighted
                        ? BotanicalTheme.primarySoft.opacity(isDark ? 0.95 : 1.0)
                        : BotanicalTheme.surface.opacity(isDark ? 0.58 : 0.78)
                )
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(
                            isMoodHighlighted
                                ? BotanicalTheme.primary.opacity(0.42)
                                : BotanicalTheme.border.opacity(0.75),
                            lineWidth: 0.8
                        )
                )
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
            .accessibilityLabel("展开心情天气快捷选择")

            Button {
                SensoryFeedbackService.shared.lightTap()
                onCelebrateSelf()
            } label: {
                HStack(spacing: 3.5) {
                    Image(systemName: "seal.fill")
                        .font(.system(size: 11, weight: .bold))
                    Text("夸夸")
                        .font(.system(size: 11.5, weight: .bold))
                        .lineLimit(1)
                }
                .foregroundColor(BotanicalTheme.warmInk)
                .padding(.horizontal, 9)
                .frame(height: 30)
                .background(BotanicalTheme.warmBg.opacity(isDark ? 0.82 : 0.90))
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(BotanicalTheme.gold.opacity(0.42), lineWidth: 0.8)
                )
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
            .accessibilityLabel("夸夸自己")

            Button {
                SensoryFeedbackService.shared.lightTap()
                onOpenVenting()
            } label: {
                Image(systemName: "bubble.left.and.bubble.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .frame(width: 30, height: 30)
                    .background(BotanicalTheme.surface.opacity(isDark ? 0.58 : 0.78))
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(BotanicalTheme.border.opacity(0.75), lineWidth: 0.8)
                    )
                    .frame(width: 36, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
            .accessibilityLabel("向小圆雀倾诉")
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    // MARK: - 6 态全谱统一矢量天气均分快选条（开心 / 平静 / 紧绷 / 焦虑 / 难过 / 累了）

    private var moodWeatherQuickStrip: some View {
        HStack(spacing: 4) {
            ForEach(SmartEmotionCheckIn.allCases) { feeling in
                let isSelected = (manualEmotion == feeling)
                Button {
                    SensoryFeedbackService.shared.selection()
                    appState.smartCheckIn(feeling)
                    if feeling.isPositive {
                        appState.presentEmotionWeatherCare(for: feeling)
                    }
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                        lineIndex = 0
                        showMoodQuickStrip = false
                    }
                } label: {
                    VStack(spacing: 2.5) {
                        BotanicalMoodIconView(emotion: feeling, size: 18, showBackdrop: false)
                        Text(feeling.shortTitle)
                            .font(.system(size: 11, weight: isSelected ? .bold : .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.84)
                    }
                    .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        isSelected
                            ? BotanicalTheme.primary
                            : BotanicalTheme.surface.opacity(isDark ? 0.78 : 0.90)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(isSelected ? Color.clear : BotanicalTheme.border.opacity(0.85), lineWidth: 0.75)
                    )
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
            }
        }
        .padding(.vertical, 2)
    }

    private func triggerBirdJoyWave() {
        SensoryFeedbackService.shared.lightTap()
        burstCount += 1
        withAnimation(.easeInOut(duration: 0.16)) {
            lineIndex += 1
        }
        if !reduceMotion {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                wingBounce = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                withAnimation(.easeOut(duration: 0.22)) {
                    wingBounce = false
                }
            }
        }
    }
}

/// 小圆雀局部微粒子撒花（极轻量 6 粒向量火花，无重渲染压力）
private struct JoyWelcomeSparkleBurst: View {
    let trigger: Int
    @State private var expanded: Bool = false

    private let angles: [Double] = [-135, -90, -45, 25, 155, -165]

    var body: some View {
        ZStack {
            ForEach(0..<angles.count, id: \.self) { idx in
                let rad = angles[idx] * .pi / 180.0
                let dist: CGFloat = expanded ? 22 : 4
                Circle()
                    .fill(idx.isMultiple(of: 2) ? BotanicalTheme.gold : BotanicalTheme.primary)
                    .frame(width: expanded ? 3.5 : 5, height: expanded ? 3.5 : 5)
                    .offset(x: cos(rad) * dist, y: sin(rad) * dist)
                    .opacity(expanded ? 0 : 0.95)
            }
        }
        .onAppear {
            playBurst()
        }
        .onChange(of: trigger) { _ in
            playBurst()
        }
    }

    private func playBurst() {
        expanded = false
        withAnimation(.easeOut(duration: 0.48)) {
            expanded = true
        }
    }
}
