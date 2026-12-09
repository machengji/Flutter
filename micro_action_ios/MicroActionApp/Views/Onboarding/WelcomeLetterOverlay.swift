import SwiftUI

/// 「初见微步 · 手作纸艺一封信」非卡通实体质感 3D 拆封引导（三层物理信封拆件 + 跟手 3D 翻盖抽信 + 实拍压铸火漆印 + 陀螺仪微倾纸光）
struct WelcomeLetterOverlay: View {
    let onDismiss: (_ openHelp: Bool) -> Void

    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var motionService = MotionTiltService.shared

    private enum PresentationStage: Equatable {
        case sealed
        case opening
        case letter
    }

    @State private var stage: PresentationStage = .sealed
    @State private var dragOpenProgress: CGFloat = 0.0
    @State private var autoOpenProgress: CGFloat = 0.0
    @State private var letterExtractOffset: CGFloat = 0.0
    @State private var lastDetentStep: Int = -1
    @State private var letterAppeared: Bool = false
    @State private var isStamped: Bool = false
    @State private var isSealing: Bool = false
    @State private var isExiting: Bool = false
    @State private var floatingDrift: Bool = false
    @State private var celebrationBloom: Bool = false

    private static let envelopeDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy.MM.dd"
        return formatter
    }()

    private static let letterDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日"
        return formatter
    }()

    private var envelopeDateText: String {
        Self.envelopeDateFormatter.string(from: Date())
    }

    private var letterDateText: String {
        Self.letterDateFormatter.string(from: Date())
    }

    var body: some View {
        GeometryReader { geo in
            let tiltX = reduceMotion ? 0 : Double(motionService.tilt.width)
            let tiltY = reduceMotion ? 0 : Double(motionService.tilt.height)

            ZStack {
                // 1. 高定晨雾水彩宣纸舞台底图
                Image("WelcomeLetterStageBg")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                    .ignoresSafeArea()

                // 2. 极轻柔边缘水彩花叶漂浮氛围（受 Reduce Motion 控制，严禁任何星星/闪光符号）
                ambientBotanicalLayer(in: geo.size)
                    .allowsHitTesting(false)

                // 3. 主体视觉舞台
                VStack(spacing: 0) {
                    // 顶部右上角常驻克制「跳过」按钮
                    HStack {
                        Spacer()
                        Button {
                            skipLetter()
                        } label: {
                            Text("跳过")
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundColor(Color(hex: 0x3D5B4C))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(Color(hex: 0xFFFDF8).opacity(0.84))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(Color(hex: 0xD3E1D6).opacity(0.9), lineWidth: 0.85)
                                )
                                .shadow(color: Color(hex: 0x1B4332).opacity(0.06), radius: 6, y: 2)
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                        .disabled(isExiting || isSealing)
                        .accessibilityLabel("跳过开局信件")
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, max(geo.safeAreaInsets.top, 14) + 6)

                    Spacer(minLength: 10)

                    if stage == .letter {
                        letterStageView(in: geo, tiltX: tiltX, tiltY: tiltY)
                            .transition(
                                reduceMotion
                                    ? .opacity
                                    : .asymmetric(
                                        insertion: .opacity.combined(with: .scale(scale: 0.95)).combined(with: .offset(y: 20)),
                                        removal: .opacity
                                    )
                            )
                    } else {
                        envelopeStageView(in: geo, tiltX: tiltX, tiltY: tiltY)
                            .transition(.opacity)
                    }

                    Spacer(minLength: 18)
                }
            }
            .opacity(isExiting ? 0.0 : 1.0)
            .offset(y: isExiting && !reduceMotion ? -14 : 0)
            .animation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.fluidSwitch, value: stage)
            .animation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.fluidSwitch, value: isExiting)
            .onAppear {
                if !reduceMotion {
                    motionService.retain()
                    withAnimation(.easeInOut(duration: 4.8).repeatForever(autoreverses: true)) {
                        floatingDrift = true
                    }
                }
            }
            .onDisappear {
                if !reduceMotion {
                    motionService.release()
                }
            }
        }
        .ignoresSafeArea()
    }

    // MARK: - 边缘水彩花叶氛围层

    @ViewBuilder
    private func ambientBotanicalLayer(in size: CGSize) -> some View {
        ZStack {
            Image("IllustLeafSprout")
                .resizable()
                .scaledToFit()
                .frame(width: 42, height: 42)
                .opacity(celebrationBloom ? 0.82 : 0.36)
                .rotationEffect(.degrees(floatingDrift ? 12 : -6))
                .offset(x: -size.width * 0.37, y: -size.height * 0.27 + (floatingDrift ? 10 : -8))

            Image("IllustPetalApricot")
                .resizable()
                .scaledToFit()
                .frame(width: 26, height: 26)
                .opacity(celebrationBloom ? 0.86 : 0.40)
                .rotationEffect(.degrees(floatingDrift ? -18 : 8))
                .offset(x: size.width * 0.38, y: -size.height * 0.22 + (floatingDrift ? -9 : 11))

            Image("IllustLeafCluster")
                .resizable()
                .scaledToFit()
                .frame(width: 50, height: 50)
                .opacity(celebrationBloom ? 0.74 : 0.32)
                .rotationEffect(.degrees(floatingDrift ? -8 : 10))
                .offset(x: -size.width * 0.38, y: size.height * 0.30 + (floatingDrift ? -8 : 9))

            Image("IllustPetalSakura")
                .resizable()
                .scaledToFit()
                .frame(width: 24, height: 24)
                .opacity(celebrationBloom ? 0.88 : 0.38)
                .rotationEffect(.degrees(floatingDrift ? 22 : -12))
                .offset(x: size.width * 0.37, y: size.height * 0.27 + (floatingDrift ? 12 : -10))
        }
        .animation(BotanicalMotion.cardSettle, value: celebrationBloom)
    }

    // MARK: - 阶段 1：三层物理纸艺信封 + 真实 3D 翻盖抽信 + 压铸火漆印

    @ViewBuilder
    private func envelopeStageView(in geo: GeometryProxy, tiltX: Double, tiltY: Double) -> some View {
        let envelopeWidth = min(geo.size.width - 48, 344)
        let envelopeHeight = envelopeWidth * (560.0 / 754.0)
        let isOpening = (stage == .opening)
        let openFactor = isOpening ? max(Double(autoOpenProgress), Double(dragOpenProgress)) : Double(dragOpenProgress)
        let flapAngle = reduceMotion ? 0.0 : min(158.0, openFactor * 158.0)
        let isFlapBehindPaper = flapAngle > 82.0
        let sealFade = max(0.0, 1.0 - openFactor * 2.4)

        VStack(spacing: 24) {
            VStack(spacing: 7) {
                Text("给初见的你")
                    .font(.system(size: 12.5, weight: .semibold))
                    .tracking(2.6)
                    .foregroundColor(Color(hex: 0x4A6B5A).opacity(0.86))

                Text("一封来自微步的棉纸信")
                    .font(.system(size: 20, weight: .bold, design: .serif))
                    .foregroundColor(Color(hex: 0x1D4231))
            }

            // 物理 3 层叠放实体信封（背板 -> 夹层信笺 -> 下口袋 -> 3D 翻折顶盖 -> 写实压铸火漆印）
            ZStack {
                // Layer 1：信封内衬背板
                Image("WelcomeEnvelopeBack")
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(754.0 / 560.0, contentMode: .fit)
                    .frame(width: envelopeWidth)
                    .shadow(
                        color: Color(hex: 0x1B4332).opacity(0.15),
                        radius: 24,
                        x: CGFloat(-tiltX * 10.0),
                        y: CGFloat(14.0 - tiltY * 6.0)
                    )
                    .zIndex(0)

                // Layer 2：夹在信封内待抽出的专属棉纸信笺预览
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(hex: 0xFBF6EC))
                    .overlay(
                        Image("WelcomeLetterStationery")
                            .resizable()
                            .interpolation(.high)
                            .scaledToFill()
                    )
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color(hex: 0xE2D6BE), lineWidth: 0.8)
                    )
                    .frame(width: envelopeWidth - 36, height: envelopeHeight * 0.82)
                    .offset(y: -CGFloat(letterExtractOffset) - CGFloat(openFactor * 22.0))
                    .opacity(openFactor > 0.04 ? 1.0 : 0.88)
                    .zIndex(isFlapBehindPaper ? 2 : 1)

                // Layer 3：下口袋前片（带右下绿叶印花与斜折边，遮住夹层信纸下半截）
                Image("WelcomeEnvelopePocket")
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(754.0 / 560.0, contentMode: .fit)
                    .frame(width: envelopeWidth)
                    .zIndex(3)

                // Layer 4：可绕顶边真 3D 掀开的三角折盖（超过 82° 后自动落于信纸之后避免穿模）
                Image("WelcomeEnvelopeFlap")
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(754.0 / 560.0, contentMode: .fit)
                    .frame(width: envelopeWidth)
                    .brightness(flapAngle > 90.0 ? -0.05 : 0.0)
                    .rotation3DEffect(
                        .degrees(-flapAngle),
                        axis: (x: 1, y: 0, z: 0),
                        anchor: .top,
                        perspective: 0.42
                    )
                    .opacity(reduceMotion && isOpening ? 0.12 : 1.0)
                    .zIndex(isFlapBehindPaper ? 1.5 : 4)

                // 左上极淡邮戳 + 右上真实日期（贴合棉纸顶缘，随掀盖淡隐）
                VStack {
                    HStack {
                        Text("初见 · 微步")
                            .font(.system(size: 10, weight: .semibold))
                            .tracking(1.3)
                            .foregroundColor(Color(hex: 0x6E5D46).opacity(0.76))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .overlay(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .stroke(Color(hex: 0xB8A382).opacity(0.50), lineWidth: 0.85)
                            )

                        Spacer()

                        Text(envelopeDateText)
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundColor(Color(hex: 0x7A6850).opacity(0.74))
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 14)

                    Spacer()
                }
                .frame(width: envelopeWidth, height: envelopeHeight)
                .opacity(max(0.0, 1.0 - openFactor * 1.8))
                .zIndex(5)

                // Layer 5：实拍微距翡翠金纹压铸火漆印（居中落于折盖尖端）
                Image("WelcomeWaxSealReal")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 72, height: 72)
                    .shadow(
                        color: Color(hex: 0x1A3427).opacity(0.28),
                        radius: 8,
                        x: CGFloat(-tiltX * 4.0),
                        y: 5
                    )
                    .scaleEffect(1.0 + CGFloat(openFactor * 0.16))
                    .opacity(sealFade)
                    .offset(y: envelopeHeight * 0.18 - CGFloat(openFactor * 14.0))
                    .zIndex(6)
            }
            .frame(width: envelopeWidth, height: envelopeHeight)
            .tactilePaperSheenEffect(tilt: CGSize(width: tiltX, height: tiltY), enabled: !reduceMotion)
            .rotation3DEffect(
                .degrees(reduceMotion ? 0 : tiltY * -3.5),
                axis: (x: 1, y: 0, z: 0),
                perspective: 0.55
            )
            .rotation3DEffect(
                .degrees(reduceMotion ? 0 : tiltX * 4.2),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.55
            )
            .contentShape(Rectangle())
            .onTapGesture {
                openEnvelopeWithAnimation()
            }
            .gesture(
                DragGesture(minimumDistance: 10)
                    .onChanged { value in
                        guard stage == .sealed, !isExiting else { return }
                        if value.translation.height < 0 {
                            let progress = min(1.0, max(0.0, (-value.translation.height) / 145.0))
                            dragOpenProgress = progress
                            let detentStep = Int(progress * 6.0)
                            if detentStep > lastDetentStep && detentStep > 0 {
                                lastDetentStep = detentStep
                                SensoryFeedbackService.shared.playSlideStampDetent(step: detentStep, totalSteps: 6)
                            }
                        }
                    }
                    .onEnded { value in
                        guard stage == .sealed, !isExiting else { return }
                        if dragOpenProgress >= 0.36 || value.predictedEndTranslation.height < -80 {
                            completeEnvelopeOpening(from: dragOpenProgress)
                        } else {
                            lastDetentStep = -1
                            withAnimation(BotanicalMotion.pressSpring) {
                                dragOpenProgress = 0.0
                            }
                        }
                    }
            )
            .accessibilityElement(children: .combine)
            .accessibilityLabel("一封来自微步的棉纸信，轻点或向上轻拉折盖即可拆封")
            .accessibilityAddTraits(.isButton)

            HStack(spacing: 6) {
                Image(systemName: "chevron.up")
                    .font(.system(size: 11.5, weight: .semibold))
                Text("轻点火漆印，或向上轻掀折盖拆封")
                    .font(.system(size: 13.5, weight: .medium))
            }
            .foregroundColor(Color(hex: 0x4C6B5B).opacity(0.88))
        }
    }

    // MARK: - 阶段 2：纯纸艺实体棉纸信笺 + 压铸火漆落印

    @ViewBuilder
    private func letterStageView(in geo: GeometryProxy, tiltX: Double, tiltY: Double) -> some View {
        let cardWidth = min(geo.size.width - 36, 392)
        let scrollMaxHeight = max(230, min(geo.size.height - 270, 448))

        VStack(spacing: 18) {
            // 专属棉纸信笺卡片（严格置于 background + clipped，配随动纸面高光）
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 15) {
                        Text("嗨，你好呀，终于等到你啦")
                            .font(.system(size: 20.5, weight: .bold, design: .serif))
                            .foregroundColor(Color(hex: 0x1D4231))
                            .padding(.bottom, 4)

                        Group {
                            Text("我是住在微步里的小芽。我知道，有时候光是看着一大堆“应该做的事”，就已经很累了，连第一步都迈不太出去。")
                            Text("所以在我这里，把事情缩到很小很小都没关系——喝杯温水、理下桌面，或者只花两分钟开个头，全都算数。")
                            Text("不用每天都满分，也不用和自己较劲。每走完一小步，记得停一秒为自己开心一下，我也会在旁边为你加油的。")
                            Text("慢慢来就好，从今天起，我陪你一起微步成林。")
                                .fontWeight(.semibold)
                                .foregroundColor(Color(hex: 0x1D4231))
                        }
                        .font(.system(size: 15.2, weight: .regular))
                        .foregroundColor(Color(hex: 0x355344))
                        .lineSpacing(6.4)

                        // 落款与实体火漆压印区
                        HStack(alignment: .center, spacing: 12) {
                            ZStack {
                                Circle()
                                    .strokeBorder(
                                        Color(hex: 0xCBB792).opacity(isStamped ? 0.0 : 0.48),
                                        style: StrokeStyle(lineWidth: 1, dash: [3, 3])
                                    )
                                    .frame(width: 56, height: 56)

                                if isStamped {
                                    Image("WelcomeWaxSealReal")
                                        .resizable()
                                        .interpolation(.high)
                                        .scaledToFit()
                                        .frame(width: 60, height: 60)
                                        .shadow(color: Color(hex: 0x1A3427).opacity(0.24), radius: 5, y: 3)
                                        .rotationEffect(.degrees(-8))
                                        .transition(
                                            reduceMotion
                                                ? .opacity
                                                : .scale(scale: 1.42).combined(with: .opacity)
                                        )
                                }
                            }
                            .frame(width: 64, height: 64)
                            .animation(
                                reduceMotion ? BotanicalMotion.gentleFade : .spring(response: 0.28, dampingFraction: 0.66),
                                value: isStamped
                            )

                            Spacer()

                            VStack(alignment: .trailing, spacing: 4) {
                                Text("—— 一直陪着你的 · 小芽")
                                    .font(.system(size: 14.5, weight: .semibold, design: .serif))
                                    .foregroundColor(Color(hex: 0x1D4231))
                                Text(letterDateText)
                                    .font(.system(size: 12, weight: .regular, design: .monospaced))
                                    .foregroundColor(Color(hex: 0x586E62))
                            }
                        }
                        .padding(.top, 10)
                    }
                    .padding(.horizontal, 26)
                    .padding(.top, 58)
                    .padding(.bottom, 24)
                }
                .frame(maxHeight: scrollMaxHeight)
            }
            .frame(width: cardWidth)
            .background(
                ZStack {
                    Color(hex: 0xFBF6EC)
                    Image("WelcomeLetterStationery")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFill()
                }
            )
            .clipped()
            .tactilePaperSheenEffect(tilt: CGSize(width: tiltX, height: tiltY), enabled: !reduceMotion)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(Color(hex: 0xE5DAC3), lineWidth: 1.0)
            )
            .shadow(
                color: Color(hex: 0x1B4332).opacity(0.13),
                radius: 26,
                x: CGFloat(-tiltX * 8.0),
                y: 14
            )
            .rotation3DEffect(
                .degrees(reduceMotion ? 0 : tiltY * -2.2),
                axis: (x: 1, y: 0, z: 0),
                perspective: 0.65
            )
            .rotation3DEffect(
                .degrees(reduceMotion ? 0 : tiltX * 2.5),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.65
            )
            .opacity(letterAppeared ? 1.0 : 0.0)
            .offset(y: letterAppeared || reduceMotion ? 0 : 12)
            .onAppear {
                withAnimation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.cardSettle) {
                    letterAppeared = true
                }
            }

            // 底部操作区：写实火漆印章签收主按钮 + 克制使用帮助入口
            VStack(spacing: 11) {
                Button {
                    sealAndEnter()
                } label: {
                    HStack(spacing: 10) {
                        Image("WelcomeWaxSealReal")
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(width: 24, height: 24)

                        Text(isStamped ? "已盖印签收，开启微步..." : "盖印收下，开始微步")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .frame(width: cardWidth, height: 52)
                    .background(BotanicalTheme.primaryGradient)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: BotanicalTheme.primary.opacity(0.24), radius: 14, x: 0, y: 6)
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                .disabled(isSealing || isExiting)

                Button {
                    openHelpFromLetter()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "book.pages")
                            .font(.system(size: 12))
                        Text("顺便看看使用帮助")
                            .font(.system(size: 13.5, weight: .medium))
                    }
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                .disabled(isSealing || isExiting)
            }
            .opacity(letterAppeared ? 1.0 : 0.0)
        }
    }

    // MARK: - 交互动作

    private func openEnvelopeWithAnimation() {
        completeEnvelopeOpening(from: dragOpenProgress)
    }

    private func completeEnvelopeOpening(from startProgress: CGFloat) {
        guard stage == .sealed, !isExiting else { return }
        SensoryFeedbackService.shared.stampLockTick()
        autoOpenProgress = startProgress
        stage = .opening

        if reduceMotion {
            autoOpenProgress = 1.0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                guard !isExiting else { return }
                withAnimation(BotanicalMotion.gentleFade) {
                    stage = .letter
                }
            }
            return
        }

        // 第一拍：真实 3D 翻开信封顶盖
        withAnimation(.spring(response: 0.44, dampingFraction: 0.78)) {
            autoOpenProgress = 1.0
        }
        // 第二拍：信纸从背板与口袋间物理滑抽出一段
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
            guard stage == .opening, !isExiting else { return }
            withAnimation(.spring(response: 0.40, dampingFraction: 0.82)) {
                letterExtractOffset = 46.0
            }
        }
        // 第三拍：展开成完整信笺阅读视图
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.56) {
            guard !isExiting else { return }
            withAnimation(BotanicalMotion.cardSettle) {
                stage = .letter
            }
        }
    }

    private func sealAndEnter() {
        guard !isSealing, !isExiting else { return }
        isSealing = true
        SensoryFeedbackService.shared.stampImpactConfirm(
            soundEnabled: appState.soundEnabled,
            soundPack: appState.soundPack
        )
        withAnimation(reduceMotion ? BotanicalMotion.gentleFade : .spring(response: 0.28, dampingFraction: 0.66)) {
            isStamped = true
            celebrationBloom = true
        }
        let delay: Double = reduceMotion ? 0.20 : 0.54
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            finish(openHelp: false)
        }
    }

    private func openHelpFromLetter() {
        guard !isSealing, !isExiting else { return }
        SensoryFeedbackService.shared.lightTap()
        finish(openHelp: true)
    }

    private func skipLetter() {
        guard !isSealing, !isExiting else { return }
        SensoryFeedbackService.shared.lightTap()
        finish(openHelp: false)
    }

    private func finish(openHelp: Bool) {
        guard !isExiting else { return }
        isExiting = true
        let fadeDelay: Double = reduceMotion ? 0.12 : 0.20
        DispatchQueue.main.asyncAfter(deadline: .now() + fadeDelay) {
            onDismiss(openHelp)
        }
    }
}

private extension View {
    /// 纸面丝缎微倾高光（iOS 17+ 走 Metal 实时着色器，低系统与 Reduce Motion 自动直通跳过）
    @ViewBuilder
    func tactilePaperSheenEffect(tilt: CGSize, enabled: Bool) -> some View {
        if #available(iOS 17.0, *), enabled {
            self.visualEffect { content, proxy in
                content.layerEffect(
                    ShaderLibrary.tactilePaperSheen(
                        .float2(Float(proxy.size.width), Float(proxy.size.height)),
                        .float2(Float(tilt.width), Float(tilt.height))
                    ),
                    maxSampleOffset: .zero
                )
            }
        } else {
            self
        }
    }
}
