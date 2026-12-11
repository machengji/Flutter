import SwiftUI

/// 1B+ 莫兰迪双模「给正在路上的你」手作纸艺一封信
/// 保留真 3 层物理信封拆封（Back / Pocket / 3D Flap）+ iOS 17+ Metal 丝缎纸光 + 浅/深月夜松笺双模 + 可选 10 秒真实微动作（亲手勾选才记入今日第 1 步，跳过 0 写入）
struct WelcomeLetterOverlay: View {
    let initialOpenLetter: Bool
    let onDismiss: (_ openHelp: Bool, _ completedMicroAction: String?) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var motionService = MotionTiltService.shared

    private enum PresentationStage: Equatable {
        case sealed
        case opening
        case letter
    }

    private static let optionalMicroActions: [String] = [
        "深呼吸三次",
        "松开紧绷的肩膀",
        "喝一口温水"
    ]

    @State private var stage: PresentationStage
    @State private var dragOpenProgress: CGFloat = 0.0

    init(
        initialOpenLetter: Bool = false,
        onDismiss: @escaping (_ openHelp: Bool, _ completedMicroAction: String?) -> Void
    ) {
        self.initialOpenLetter = initialOpenLetter
        self.onDismiss = onDismiss
        self._stage = State(initialValue: initialOpenLetter ? .letter : .sealed)
    }
    @State private var autoOpenProgress: CGFloat = 0.0
    @State private var letterExtractOffset: CGFloat = 0.0
    @State private var selectedMicroAction: String? = nil
    @State private var isStamped: Bool = false
    @State private var isExiting: Bool = false
    @State private var isMotionRetained: Bool = false

    private var isDark: Bool { colorScheme == .dark }
    private var inkHeading: Color { isDark ? Color(hex: 0xEFF5F0) : Color(hex: 0x1D4231) }
    private var inkBody: Color { isDark ? Color(hex: 0xC6D8CD) : Color(hex: 0x355344) }
    private var inkSubtle: Color { isDark ? Color(hex: 0x94AEA0) : Color(hex: 0x586E62) }
    private var paperBorder: Color { isDark ? Color(hex: 0x9AD6B6).opacity(0.24) : Color(hex: 0xE5DAC3) }

    private static let envelopeDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy.MM.dd"
        return f
    }()

    private static let letterDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月d日"
        return f
    }()

    var body: some View {
        GeometryReader { geo in
            let tilt = reduceMotion ? .zero : motionService.tilt
            let tiltX = Double(tilt.width)
            let tiltY = Double(tilt.height)

            ZStack {
                ambientPetalLayer(in: geo.size, tiltX: tiltX, tiltY: tiltY)
                    .allowsHitTesting(false)

                VStack(spacing: 0) {
                    HStack {
                        Spacer()
                        Button {
                            finish(openHelp: false, commitAction: false)
                        } label: {
                            Text("跳过")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(isDark ? Color(hex: 0xCFE0D5) : Color(hex: 0x4A6557))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 6.5)
                                .background(
                                    Capsule()
                                        .fill(isDark ? Color(hex: 0x16261F).opacity(0.80) : Color(hex: 0xFFFDF8).opacity(0.82))
                                )
                                .overlay(
                                    Capsule()
                                        .stroke(isDark ? Color(hex: 0x9AD6B6).opacity(0.28) : Color(hex: 0xC4B89E).opacity(0.55), lineWidth: 1)
                                )
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                        .disabled(isExiting)
                        .accessibilityLabel("跳过开局棉纸信")
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)

                    Spacer(minLength: 10)

                    if stage == .letter {
                        letterStageView(tilt: tilt, tiltX: tiltX, tiltY: tiltY)
                            .transition(.opacity.combined(with: .scale(scale: reduceMotion ? 1.0 : 0.96)))
                    } else {
                        envelopeStageView(tilt: tilt, tiltX: tiltX, tiltY: tiltY)
                            .transition(.opacity)
                    }

                    Spacer(minLength: 16)
                }
            }
            .opacity(isExiting ? 0 : 1)
            .offset(y: (isExiting && !reduceMotion) ? -12 : 0)
            .animation(.easeInOut(duration: 0.24), value: isExiting)
        }
        .background {
            Image(isDark ? "CanopyWelcomeStageDark" : "CanopyWelcomeStageLight")
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .ignoresSafeArea()
        }
        .onAppear {
            if !reduceMotion && !isMotionRetained {
                isMotionRetained = true
                motionService.retain()
            }
        }
        .onDisappear {
            if isMotionRetained {
                isMotionRetained = false
                motionService.release()
            }
        }
    }

    private func ambientPetalLayer(in size: CGSize, tiltX: Double, tiltY: Double) -> some View {
        ZStack {
            Image("CanopyWelcomePetalLeaf")
                .resizable()
                .scaledToFit()
                .frame(width: 44)
                .opacity(isDark ? (isStamped ? 0.65 : 0.34) : (isStamped ? 0.82 : 0.44))
                .rotationEffect(.degrees(tiltX * 8 - 12))
                .position(x: 36, y: size.height * 0.16)

            Image("CanopyWelcomePetalLeaf")
                .resizable()
                .scaledToFit()
                .frame(width: 48)
                .scaleEffect(x: -1, y: 1)
                .opacity(isDark ? (isStamped ? 0.65 : 0.32) : (isStamped ? 0.84 : 0.42))
                .rotationEffect(.degrees(-tiltY * 10 + 14))
                .position(x: size.width - 38, y: size.height * 0.84)
        }
    }

    // MARK: - 阶段 1：三层物理纸艺信封拆封

    private func envelopeStageView(tilt: CGSize, tiltX: Double, tiltY: Double) -> some View {
        let openFactor = stage == .opening ? max(autoOpenProgress, dragOpenProgress) : dragOpenProgress
        let flapAngle = reduceMotion ? 0 : min(176.0, Double(openFactor) * 176.0)
        let isFlapBehind = flapAngle > 82
        let sealOpacity = max(0.0, 1.0 - Double(openFactor) * 2.4)

        return VStack(spacing: 22) {
            VStack(spacing: 6) {
                Text("给正在路上的你")
                    .font(.system(size: 12.5, weight: .semibold))
                    .tracking(3.2)
                    .foregroundColor(inkSubtle)
                Text("一封来自微步的棉纸信")
                    .font(.system(size: 21, weight: .bold, design: .serif))
                    .foregroundColor(inkHeading)
            }

            ZStack {
                // Layer 1: 内衬棉纸背板
                Image("WelcomeEnvelopeBack")
                    .resizable()
                    .scaledToFit()
                    .brightness(isDark ? -0.22 : 0)
                    .saturation(isDark ? 0.84 : 1.0)
                    .shadow(color: Color(hex: 0x0A1A12).opacity(isDark ? 0.46 : 0.16), radius: 16, x: -tiltX * 6, y: 12)
                    .zIndex(0)

                // Layer 2: 夹层棉纸/月夜松笺信纸
                Image(isDark ? "CanopyWelcomePaperDark" : "CanopyCardWaxLinen")
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(paperBorder, lineWidth: 1))
                    .padding(.horizontal, 18)
                    .padding(.top, 24)
                    .padding(.bottom, 20)
                    .offset(y: -(letterExtractOffset + openFactor * 22))
                    .zIndex(isFlapBehind ? 2 : 1)

                // Layer 3: 前片下口袋
                Image("WelcomeEnvelopePocket")
                    .resizable()
                    .scaledToFit()
                    .brightness(isDark ? -0.22 : 0)
                    .saturation(isDark ? 0.84 : 1.0)
                    .zIndex(3)
                    .allowsHitTesting(false)

                // Layer 4: 可绕顶部真实 3D 翻起的三角棉纸折盖
                Image("WelcomeEnvelopeFlap")
                    .resizable()
                    .scaledToFit()
                    .brightness(isDark ? -0.22 : (flapAngle > 85 ? -0.05 : 0))
                    .saturation(isDark ? 0.84 : 1.0)
                    .rotation3DEffect(.degrees(flapAngle), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.45)
                    .opacity((reduceMotion && stage == .opening) ? 0.15 : 1.0)
                    .zIndex(isFlapBehind ? 1.5 : 4)
                    .allowsHitTesting(false)

                // 邮戳与当天日期
                VStack {
                    HStack {
                        Text("温柔契约 · 微步")
                            .font(.system(size: 10, weight: .semibold))
                            .tracking(1.2)
                            .foregroundColor(Color(hex: 0x6E5D46).opacity(0.84))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color(hex: 0xA28C6C).opacity(0.55), lineWidth: 1))
                        Spacer()
                        Text(Self.envelopeDateFormatter.string(from: Date()))
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(Color(hex: 0x7A6850).opacity(0.80))
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 14)
                    Spacer()
                }
                .opacity(max(0, 1.0 - Double(openFactor) * 1.8))
                .zIndex(5)
                .allowsHitTesting(false)

                // Layer 5: 小圆雀推印火漆章
                ZStack {
                    Circle()
                        .fill(Color(hex: 0x1F4E3A).opacity(0.92))
                        .frame(width: 64, height: 64)
                        .overlay(
                            Circle()
                                .stroke(Color(hex: 0xE6C682).opacity(0.75), lineWidth: 1.5)
                        )
                    Image("CanopyBirdStamp")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 54, height: 54)
                }
                    .offset(y: 44 - openFactor * 14)
                    .scaleEffect(1.0 + openFactor * 0.14)
                    .opacity(sealOpacity)
                    .shadow(color: Color(hex: 0x0E2218).opacity(0.32), radius: 7, y: 5)
                    .zIndex(6)
                    .allowsHitTesting(false)
            }
            .aspectRatio(754.0 / 560.0, contentMode: .fit)
            .frame(maxWidth: 332)
            .padding(.horizontal, 20)
            .tactilePaperSheenModifier(tilt: tilt, enabled: !reduceMotion)
            .rotation3DEffect(.degrees(reduceMotion ? 0 : tiltY * -4.0), axis: (x: 1, y: 0, z: 0))
            .rotation3DEffect(.degrees(reduceMotion ? 0 : tiltX * 4.5), axis: (x: 0, y: 1, z: 0))
            .contentShape(Rectangle())
            .onTapGesture {
                completeOpening(startProg: dragOpenProgress)
            }
            .gesture(
                DragGesture(minimumDistance: 6)
                    .onChanged { value in
                        guard stage == .sealed, !isExiting else { return }
                        let dy = -value.translation.height
                        dragOpenProgress = dy > 0 ? min(1.0, dy / 145.0) : 0
                    }
                    .onEnded { _ in
                        guard stage == .sealed, !isExiting else { return }
                        if dragOpenProgress >= 0.34 {
                            completeOpening(startProg: dragOpenProgress)
                        } else {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                                dragOpenProgress = 0
                            }
                        }
                    }
            )

            HStack(spacing: 5) {
                Image(systemName: "chevron.up")
                    .font(.system(size: 12, weight: .semibold))
                Text("轻点火漆印，或向上掀开折盖拆封")
                    .font(.system(size: 13, weight: .medium))
            }
            .foregroundColor(inkSubtle)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ui_snapshot_ready_welcome_envelope")
    }

    // MARK: - 阶段 2：棉纸/月夜松笺阅读 + 可选 10 秒真实微动作 + 实体火漆盖印

    private func letterStageView(tilt: CGSize, tiltX: Double, tiltY: Double) -> some View {
        VStack(spacing: 13) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("内在小孩温柔契约")
                                .font(.system(size: 10.5, weight: .bold))
                                .tracking(2.0)
                                .foregroundColor(inkSubtle)
                            Text("给正在路上的你")
                                .font(.system(size: 18, weight: .bold, design: .serif))
                                .foregroundColor(inkHeading)
                        }

                        VStack(alignment: .leading, spacing: 7) {
                            Text("我知道，有时候光是看着清单上那些「应该做的事」，肩膀就已经悄悄绷紧了，连迈出第一步都显得很沉。")
                            Text("在微步这里，我们定一个温柔的小契约：允许自己把难事拆到很小很小——喝一口温水、理清桌角、或者只花两分钟开个头，每一下都真真实实地算数。")
                            Text("不必每天满分，也不必用责备逼自己前进。做完一件小事就停两秒肯定一下自己，像夸一位认真走路的小朋友那样温柔。")
                            Text("慢慢来就好，从今天起，微步陪你把每一小步长成一片安静的林荫。")
                                .fontWeight(.semibold)
                                .foregroundColor(inkHeading)
                        }
                        .font(.system(size: 13))
                        .foregroundColor(inkBody)
                        .lineSpacing(4)

                        // 可选 10 秒真实微动作（亲手勾选才记下今日第 1 步，未选 0 写入）
                        VStack(alignment: .leading, spacing: 7) {
                            Text("可选 · 此刻先做一件 10 秒小事（勾选后盖印即记下今日第 1 步）")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(inkHeading)

                            HStack(spacing: 6) {
                                ForEach(Self.optionalMicroActions, id: \.self) { action in
                                    let checked = selectedMicroAction == action
                                    Button {
                                        SensoryFeedbackService.shared.selection()
                                        selectedMicroAction = checked ? nil : action
                                    } label: {
                                        HStack(spacing: 3) {
                                            if checked {
                                                Image(systemName: "checkmark")
                                                    .font(.system(size: 9.5, weight: .bold))
                                            }
                                            Text(action)
                                                .font(.system(size: 11, weight: .semibold))
                                                .lineLimit(1)
                                        }
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 6)
                                        .foregroundColor(checked ? (isDark ? Color(hex: 0x091710) : .white) : inkBody)
                                        .background(
                                            Capsule()
                                                .fill(checked ? (isDark ? Color(hex: 0x6ECC9E) : Color(hex: 0x1B5E42)) : (isDark ? Color.white.opacity(0.08) : Color.white.opacity(0.88)))
                                        )
                                        .overlay(
                                            Capsule()
                                                .stroke(checked ? Color.clear : (isDark ? Color(hex: 0x9AD6B6).opacity(0.24) : Color(hex: 0x1B5E42).opacity(0.18)), lineWidth: 1)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(isDark ? Color(hex: 0x0C1813).opacity(0.66) : Color(hex: 0xF1F6F0).opacity(0.84))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .stroke(isDark ? Color(hex: 0x9AD6B6).opacity(0.22) : Color(hex: 0x1B5E42).opacity(0.14), lineWidth: 1)
                        )

                        // 落款 + 火漆落印槽
                        HStack {
                            Button {
                                handleSealEnter()
                            } label: {
                                ZStack {
                                    Circle()
                                        .stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                                        .foregroundColor(isDark ? Color(hex: 0xDAC89C).opacity(0.46) : Color(hex: 0xB8A07A).opacity(0.58))
                                        .frame(width: 44, height: 44)
                                        .opacity(isStamped ? 0 : 1)

                                    if isStamped {
                                        ZStack {
                                            Circle()
                                                .fill(Color(hex: 0x245C42).opacity(0.92))
                                                .frame(width: 48, height: 48)
                                                .overlay(Circle().stroke(Color(hex: 0xE9C97B), lineWidth: 1.4))
                                            Image("CanopyBirdStamp")
                                                .resizable()
                                                .interpolation(.high)
                                                .scaledToFit()
                                                .frame(width: 38, height: 38)
                                        }
                                        .rotationEffect(.degrees(-8))
                                        .transition(.scale(scale: 0.72).combined(with: .opacity))
                                    }
                                }
                                .frame(width: 52, height: 52)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("轻点此处盖印收下")

                            Spacer()

                            VStack(alignment: .trailing, spacing: 3) {
                                Text("— 陪你慢慢走的 · 微步")
                                    .font(.system(size: 13, weight: .semibold, design: .serif))
                                    .foregroundColor(inkHeading)
                                Text(Self.letterDateFormatter.string(from: Date()))
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundColor(inkSubtle)
                            }
                        }
                        .padding(.top, 2)
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(isDark ? Color(hex: 0x12221B).opacity(0.80) : Color(hex: 0xFCF8F1).opacity(0.86))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(isDark ? Color(hex: 0x9AD6B6).opacity(0.16) : Color(hex: 0xDACEBA).opacity(0.48), lineWidth: 1)
                    )
                    .padding(14)
            }
            .frame(maxWidth: 356, maxHeight: 500)
            .background {
                Image(isDark ? "CanopyWelcomePaperDark" : "CanopyCardWaxLinen")
                    .resizable()
                    .scaledToFill()
                    .tactilePaperSheenModifier(tilt: tilt, enabled: !reduceMotion)
                    .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(paperBorder, lineWidth: 1))
            .shadow(color: Color.black.opacity(isDark ? 0.44 : 0.14), radius: 22, y: 12)
            .rotation3DEffect(.degrees(reduceMotion ? 0 : tiltY * -2.0), axis: (x: 1, y: 0, z: 0))
            .rotation3DEffect(.degrees(reduceMotion ? 0 : tiltX * 2.2), axis: (x: 0, y: 1, z: 0))
            .padding(.horizontal, 18)

            Button {
                handleSealEnter()
            } label: {
                HStack(spacing: 10) {
                    Image("CanopyBirdStamp")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 32, height: 32)
                        .rotationEffect(.degrees(isStamped ? -8 : 0))
                        .scaleEffect(isStamped ? 1.10 : 1.0)

                    Text(
                        isStamped
                            ? "已盖印签收 · 开启微步"
                            : (selectedMicroAction.map { "盖印收下 · 记下「\($0)」" } ?? "盖印收下 · 开始微步")
                    )
                    .font(.system(size: 14.5, weight: .bold))
                    .lineLimit(1)
                }
                .foregroundColor(isDark ? Color(hex: 0x091710) : .white)
                .padding(.horizontal, 22)
                .frame(height: 50)
                .background(BotanicalTheme.primaryGradient)
                .clipShape(Capsule())
                .shadow(color: BotanicalTheme.primaryGlow, radius: 12, y: 5)
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))

            Button {
                finish(openHelp: true, commitAction: false)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "book.pages")
                        .font(.system(size: 12))
                    Text("顺便看看使用帮助")
                        .font(.system(size: 13, weight: .medium))
                }
                .foregroundColor(inkSubtle)
            }
            .buttonStyle(.plain)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ui_snapshot_ready_welcome_letter")
    }

    private func completeOpening(startProg: CGFloat) {
        guard stage == .sealed, !isExiting else { return }
        SensoryFeedbackService.shared.lightTap()
        autoOpenProgress = startProg
        stage = .opening
        if reduceMotion {
            autoOpenProgress = 1.0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { stage = .letter }
            return
        }
        withAnimation(.easeOut(duration: 0.36)) { autoOpenProgress = 1.0 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.21) {
            withAnimation(.spring(response: 0.40, dampingFraction: 0.80)) { letterExtractOffset = 46 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.58) {
            withAnimation(BotanicalMotion.fluidSwitch) { stage = .letter }
        }
    }

    private func handleSealEnter() {
        guard !isStamped, !isExiting else { return }
        SensoryFeedbackService.shared.stampImpactConfirm(soundEnabled: true, soundPack: .crystalBell)
        withAnimation(reduceMotion ? .none : .spring(response: 0.28, dampingFraction: 0.72)) {
            isStamped = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.22 : 0.54)) {
            finish(openHelp: false, commitAction: true)
        }
    }

    private func finish(openHelp: Bool, commitAction: Bool) {
        guard !isExiting else { return }
        isExiting = true
        let chosen = commitAction ? selectedMicroAction : nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
            onDismiss(openHelp, chosen)
        }
    }
}

private extension View {
    @ViewBuilder
    func tactilePaperSheenModifier(tilt: CGSize, enabled: Bool) -> some View {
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
