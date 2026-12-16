import SwiftUI

/// 首页顶部「小圆雀开心迎门条」
/// - 左侧真逐帧小圆雀点击可挥翅弹跳 + 局部花瓣微粒子撒花 + 轮换微甜迎门语 / 昨日真实高光回放（绝不伪造）
/// - 右侧暖金「夸夸自己」小章（一键放烟花）与轻「倾诉」入口，不抢占清单主视野
struct BirdCompanionWhisperBar: View {
    @EnvironmentObject private var appState: AppState
    var onOpenVenting: () -> Void
    var onCelebrateSelf: () -> Void = {}

    @State private var lineIndex: Int = 0
    @State private var burstCount: Int = 0
    @State private var wingBounce: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var activeRadar: BirdMoodRadarSnapshot {
        appState.birdMoodRadar ?? appState.buildLocalBirdRadarSnapshot()
    }

    private var yesterdayHighlight: ShineRecord? {
        appState.yesterdayRealHighlightRecord()
    }

    private var joyGreetingLines: [(tag: String?, text: String)] {
        var lines: [(String?, String)] = []
        if let rec = yesterdayHighlight {
            lines.append(("昨日高光", "昨天做成了「\(rec.title)」"))
        }
        if appState.todayShineSteps > 0 {
            lines.append(("今日已亮", "今天已经亮了 \(appState.todayShineSteps) 次"))
        }
        lines.append((nil, "今天按自己节奏来就好"))
        lines.append((nil, "此刻开心就可以先夸夸自己"))
        lines.append((nil, "能照顾好自己就很棒"))
        return lines
    }

    private var currentLine: (tag: String?, text: String) {
        let lines = joyGreetingLines
        guard !lines.isEmpty else {
            return (activeRadar.statusLabel, activeRadar.whisper)
        }
        return lines[lineIndex % lines.count]
    }

    private var birdPerf: CanopyBirdPerformance {
        if wingBounce { return .welcomeWave }
        if appState.todayShineSteps > 0 { return .cheerClap }
        return CanopyBirdPerformance.fromIllustrationAsset(activeRadar.pose.assetName) ?? .welcomeWave
    }

    var body: some View {
        HStack(spacing: 8) {
            // 左侧互动区：点小圆雀挥翅撒花并轮换迎门语 / 昨日真实高光
            Button {
                triggerBirdJoyWave()
            } label: {
                HStack(spacing: 9) {
                    ZStack {
                        Circle()
                            .fill(BotanicalTheme.primarySoft.opacity(0.92))
                            .frame(width: 34, height: 34)

                        LivingCanopyBirdView(
                            performance: birdPerf,
                            size: 32,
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

                    VStack(alignment: .leading, spacing: 1.5) {
                        if currentLine.tag != nil || (activeRadar.source == .aiPerception && yesterdayHighlight == nil) {
                            HStack(spacing: 5) {
                                if let tag = currentLine.tag {
                                    Text(tag)
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(
                                            tag == "昨日高光"
                                                ? BotanicalTheme.warmInk
                                                : BotanicalTheme.primaryDark
                                        )
                                }
                                if activeRadar.source == .aiPerception && yesterdayHighlight == nil {
                                    Text("AI 陪伴")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundColor(BotanicalTheme.warmInk)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(BotanicalTheme.signalSoft)
                                        .clipShape(Capsule())
                                }
                            }
                        }

                        Text(currentLine.text)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
            .accessibilityLabel("轻点小圆雀挥翅互动并换一句迎门语")

            // 右侧操作区：暖金「夸夸自己」小章 + 轻「倾诉」
            HStack(spacing: 5) {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    onCelebrateSelf()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "seal.fill")
                            .font(.system(size: 10, weight: .bold))
                        Text("夸夸自己")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(BotanicalTheme.warmBg)
                    .overlay(
                        Capsule()
                            .stroke(BotanicalTheme.gold.opacity(0.42), lineWidth: 0.85)
                    )
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    onOpenVenting()
                } label: {
                    Image(systemName: "bubble.left.and.bubble.right")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .frame(width: 28, height: 28)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Circle())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                .accessibilityLabel("向小圆雀倾诉")
            }
            .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(BotanicalTheme.surface.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .stroke(BotanicalTheme.border, lineWidth: 0.9)
        )
    }

    private func triggerBirdJoyWave() {
        SensoryFeedbackService.shared.lightTap()
        burstCount += 1
        withAnimation(.easeInOut(duration: 0.16)) {
            lineIndex += 1
        }
        if !reduceMotion {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.55)) {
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
