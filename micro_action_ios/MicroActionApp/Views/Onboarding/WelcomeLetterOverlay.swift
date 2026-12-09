import SwiftUI

/// 「初见微步 · 手作信封与一封信」一次性开局引导视图
struct WelcomeLetterOverlay: View {
    let onDismiss: (_ openHelp: Bool) -> Void

    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum PresentationStage: Equatable {
        case sealed
        case opening
        case letter
    }

    @State private var stage: PresentationStage = .sealed
    @State private var dragLiftOffset: CGFloat = 0
    @State private var letterAppeared: Bool = false
    @State private var isStamped: Bool = false
    @State private var isSealing: Bool = false
    @State private var isExiting: Bool = false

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
            ZStack {
                // 承接 LaunchSplashOverlay 同源宣纸晨雾柔白渐变，消散后无缝显露信封
                LinearGradient(
                    stops: [
                        .init(color: Color(hex: 0xF8FAF6), location: 0.0),
                        .init(color: Color(hex: 0xFBF9F4), location: 0.52),
                        .init(color: Color(hex: 0xF2F7F3), location: 1.0)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                VStack(spacing: 0) {
                    // 顶部右上角常驻克制「跳过」按钮
                    HStack {
                        Spacer()
                        Button {
                            skipLetter()
                        } label: {
                            Text("跳过")
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundColor(Color(hex: 0x4C6B5B))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(Color(hex: 0xFFFFFF).opacity(0.76))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(Color(hex: 0xD8E7DE).opacity(0.9), lineWidth: 0.8)
                                )
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                        .disabled(isExiting || isSealing)
                        .accessibilityLabel("跳过开局信件")
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, max(geo.safeAreaInsets.top, 14) + 6)

                    Spacer(minLength: 12)

                    if stage == .letter {
                        letterStageView(in: geo)
                            .transition(
                                reduceMotion
                                    ? .opacity
                                    : .asymmetric(
                                        insertion: .opacity.combined(with: .scale(scale: 0.94)).combined(with: .offset(y: 22)),
                                        removal: .opacity
                                    )
                            )
                    } else {
                        envelopeStageView(in: geo)
                            .transition(.opacity)
                    }

                    Spacer(minLength: 18)
                }
            }
            .opacity(isExiting ? 0.0 : 1.0)
            .offset(y: isExiting && !reduceMotion ? -14 : 0)
            .animation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.fluidSwitch, value: stage)
            .animation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.fluidSwitch, value: isExiting)
        }
        .ignoresSafeArea()
    }

    // MARK: - 阶段 1：手作棉纸信封 + 小芽火漆印

    @ViewBuilder
    private func envelopeStageView(in geo: GeometryProxy) -> some View {
        let envelopeWidth = min(geo.size.width - 48, 340)
        let envelopeHeight: CGFloat = 236
        let isOpening = (stage == .opening)

        VStack(spacing: 26) {
            VStack(spacing: 6) {
                Text("给初见的你")
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(2.2)
                    .foregroundColor(Color(hex: 0x4C6B5B).opacity(0.85))
                Text("小芽给你寄来了一封小信")
                    .font(.system(size: 18, weight: .semibold, design: .serif))
                    .foregroundColor(Color(hex: 0x1D4231))
            }

            ZStack {
                // 信封内衬微露白边（开盖时提示信纸准备抽出）
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(hex: 0xFCF9F2))
                    .frame(width: envelopeWidth - 20, height: envelopeHeight - 24)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color(hex: 0xE7DBC5), lineWidth: 0.8)
                    )
                    .offset(y: isOpening && !reduceMotion ? -22 : 0)
                    .animation(BotanicalMotion.cardSettle, value: isOpening)

                // 信封主袋体
                ZStack(alignment: .top) {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: 0xFBF6EC), Color(hex: 0xF3E9D6)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    // 细微左右与底部折缝线
                    EnvelopePocketLinesShape()
                        .stroke(Color(hex: 0xD6C5A7).opacity(0.55), lineWidth: 1.0)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                    // 顶部信息：左上角邮戳 + 右上角真实日期
                    HStack {
                        Text("初见 · 微步")
                            .font(.system(size: 11, weight: .semibold))
                            .tracking(1.4)
                            .foregroundColor(Color(hex: 0x6E5D46).opacity(0.76))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(Color(hex: 0xB8A382).opacity(0.55), lineWidth: 0.9)
                            )

                        Spacer()

                        Text(envelopeDateText)
                            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                            .foregroundColor(Color(hex: 0x7A6850).opacity(0.75))
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 16)

                    // 上翻三角信封折盖（支持 3D 翻开，Reduce Motion 自动降级为淡隐）
                    EnvelopeFlapShape()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: 0xFDF9F1), Color(hex: 0xEFE2CA)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            EnvelopeFlapShape()
                                .stroke(Color(hex: 0xD4C2A3).opacity(0.72), lineWidth: 1.0)
                        )
                        .clipShape(TopRoundedClipShape(radius: 20))
                        .frame(width: envelopeWidth, height: envelopeHeight * 0.56)
                        .rotation3DEffect(
                            .degrees(isOpening && !reduceMotion ? -148 : 0),
                            axis: (x: 1, y: 0, z: 0),
                            anchor: .top,
                            perspective: 0.45
                        )
                        .opacity(isOpening && reduceMotion ? 0.25 : 1.0)
                        .animation(.spring(response: 0.44, dampingFraction: 0.82), value: isOpening)

                    // 封口中央：原生双态小芽火漆印（Idle -> Blooming）
                    ZStack {
                        Image("IllustWaxSealIdle")
                            .resizable()
                            .scaledToFit()
                            .opacity(isOpening ? 0.0 : 1.0)
                            .scaleEffect(isOpening ? 0.86 : 1.0)

                        Image("IllustWaxSealBlooming")
                            .resizable()
                            .scaledToFit()
                            .opacity(isOpening ? 1.0 : 0.0)
                            .scaleEffect(isOpening ? 1.06 : 0.78)
                    }
                    .frame(width: 78, height: 78)
                    .shadow(color: Color(hex: 0x5E3E22).opacity(0.18), radius: 8, y: 4)
                    .offset(y: envelopeHeight * 0.56 - 39)
                    .animation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.pressSpring, value: isOpening)
                }
                .frame(width: envelopeWidth, height: envelopeHeight)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color(hex: 0xDFD1B8), lineWidth: 1.0)
                )
                .shadow(color: Color(hex: 0x1B4332).opacity(0.10), radius: 24, x: 0, y: 12)
                .offset(y: dragLiftOffset)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                openEnvelope()
            }
            .gesture(
                DragGesture(minimumDistance: 12)
                    .onChanged { value in
                        guard stage == .sealed, !isExiting else { return }
                        if value.translation.height < 0 {
                            let damped = max(-28, value.translation.height * 0.25)
                            dragLiftOffset = reduceMotion ? 0 : damped
                        }
                    }
                    .onEnded { value in
                        guard stage == .sealed, !isExiting else { return }
                        if value.translation.height < -36 || value.predictedEndTranslation.height < -60 {
                            dragLiftOffset = 0
                            openEnvelope()
                        } else {
                            withAnimation(BotanicalMotion.pressSpring) {
                                dragLiftOffset = 0
                            }
                        }
                    }
            )
            .accessibilityElement(children: .combine)
            .accessibilityLabel("致你的一封信，轻点或向上轻划即可拆封")
            .accessibilityAddTraits(.isButton)

            HStack(spacing: 6) {
                Image(systemName: "chevron.up")
                    .font(.system(size: 11.5, weight: .semibold))
                Text("轻点火漆印，或向上轻划拆封")
                    .font(.system(size: 13.5, weight: .medium))
            }
            .foregroundColor(Color(hex: 0x4C6B5B).opacity(0.86))
        }
    }

    // MARK: - 阶段 2：单屏手作棉纸信笺

    @ViewBuilder
    private func letterStageView(in geo: GeometryProxy) -> some View {
        let cardWidth = min(geo.size.width - 36, 392)
        let scrollMaxHeight = max(240, min(geo.size.height - 270, 440))

        VStack(spacing: 18) {
            // 纸面正文卡片（严格将海报放入 background + clipped，绝不撑破尺寸边界）
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 15) {
                        Text("嗨，你好呀，终于等到你啦")
                            .font(.system(size: 21, weight: .bold, design: .serif))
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
                        .lineSpacing(6.5)

                        // 落款与签收印记区
                        HStack(alignment: .center, spacing: 12) {
                            ZStack {
                                Circle()
                                    .strokeBorder(
                                        Color(hex: 0xCBB792).opacity(isStamped ? 0.0 : 0.45),
                                        style: StrokeStyle(lineWidth: 1, dash: [3, 3])
                                    )
                                    .frame(width: 50, height: 50)

                                if isStamped {
                                    Image("IllustGoldStampMark")
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 56, height: 56)
                                        .opacity(0.86)
                                        .rotationEffect(.degrees(-8))
                                        .transition(
                                            reduceMotion
                                                ? .opacity
                                                : .scale(scale: 1.38).combined(with: .opacity)
                                        )
                                }
                            }
                            .frame(width: 58, height: 58)
                            .animation(
                                reduceMotion ? BotanicalMotion.gentleFade : .spring(response: 0.28, dampingFraction: 0.68),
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
                    .padding(.top, 56)
                    .padding(.bottom, 24)
                }
                .frame(maxHeight: scrollMaxHeight)
            }
            .frame(width: cardWidth)
            .background(
                ZStack {
                    Color(hex: 0xFAF6ED)
                    Image("IllustCelebrationPoster")
                        .resizable()
                        .scaledToFill()
                }
            )
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(Color(hex: 0xE6DBC4), lineWidth: 1.0)
            )
            .shadow(color: Color(hex: 0x1B4332).opacity(0.11), radius: 26, x: 0, y: 14)
            .opacity(letterAppeared ? 1.0 : 0.0)
            .offset(y: letterAppeared || reduceMotion ? 0 : 12)
            .onAppear {
                withAnimation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.cardSettle) {
                    letterAppeared = true
                }
            }

            // 底部固定操作区：盖章签收主按钮 + 克制使用帮助次级链
            VStack(spacing: 12) {
                Button {
                    sealAndEnter()
                } label: {
                    HStack(spacing: 10) {
                        Image("MascotTinyStep")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 24, height: 24)
                            .clipShape(Circle())
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(0.65), lineWidth: 0.8)
                            )

                        Text(isStamped ? "已盖章签收，开启微步..." : "盖章收下，开始微步")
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

    private func openEnvelope() {
        guard stage == .sealed, !isExiting else { return }
        SensoryFeedbackService.shared.stampLockTick()
        withAnimation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.cardSettle) {
            stage = .opening
        }
        let delay: Double = reduceMotion ? 0.06 : 0.36
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            guard !isExiting else { return }
            withAnimation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.cardSettle) {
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
        withAnimation(reduceMotion ? BotanicalMotion.gentleFade : .spring(response: 0.28, dampingFraction: 0.68)) {
            isStamped = true
        }
        let delay: Double = reduceMotion ? 0.18 : 0.42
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

// MARK: - 纯矢量信封几何轮廓

private struct EnvelopeFlapShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct EnvelopePocketLinesShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let centerY = rect.height * 0.56
        // 左右内侧对角折线与底部封口折线
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX - 24, y: centerY - 6))
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX + 24, y: centerY - 6))
        return path
    }
}

private struct TopRoundedClipShape: Shape {
    var radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let bezier = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: [.topLeft, .topRight],
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(bezier.cgPath)
    }
}
