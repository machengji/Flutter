import SwiftUI

/// 1B+ 100 步 6 群落无描边成长树全屏视图
/// - 1 步 = 1 叶（100 步圆满封存并解锁下一群落，休眠永不枯萎）
/// - 三层混合 120Hz Canvas 渲染（背景双模群落原画 + 无描边树干/5 阶生态件 + 100 叶槽 Canvas 命中回看）
/// - 消除双重爆音 Bug（按住送一缕晨光仅触发单次感官反馈，emitSensory: false）
struct GrowthTreeFullScreenView: View {
    var initialShowGallery: Bool = false

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedTreeIndex: Int? = nil
    @State private var showGallery: Bool
    @State private var selectedLeafInfo: SelectedLeafRecord? = nil
    @State private var morningLightQuote: String? = nil
    @State private var shakeDeg: Double = 0
    @State private var gentleBreeze: Bool = false
    @State private var quoteIdx: Int = 0
    @State private var burstId: Int = 0

    init(initialShowGallery: Bool = false) {
        self.initialShowGallery = initialShowGallery
        self._showGallery = State(initialValue: initialShowGallery)
    }

    private struct SelectedLeafRecord: Equatable {
        let stepIndexInTree: Int
        let record: ShineRecord?
    }

    private static let morningLightQuotes: [String] = [
        "这一缕晨光已经落进树冠里，谢谢一直认真走路的自己。",
        "哪怕今天什么清单都没勾，停下来照顾此刻的呼吸也很算数。",
        "慢一点没关系，树干一直稳稳站在这里陪着你。"
    ]

    private static let recordDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "M月d日 HH:mm"
        return f
    }()

    private static let todayTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    private var isDark: Bool { colorScheme == .dark }
    private var hudPillBg: Color { isDark ? Color(hex: 0x12201A).opacity(0.84) : Color(hex: 0xFAF6ED).opacity(0.88) }
    private var hudPillBorder: Color { isDark ? Color(hex: 0x9AD6B6).opacity(0.24) : Color.white.opacity(0.88) }
    private var hudInkPrimary: Color { isDark ? Color(hex: 0xEFF5F0) : Color(hex: 0x1D4432) }
    private var hudInkSecondary: Color { isDark ? Color(hex: 0xB4C9BC) : Color(hex: 0x3D5E4C) }

    /// 按时间正序排列（最老记录长在树冠第 1 片叶，最新记录长在最新叶片）
    private var chronologicalRecords: [ShineRecord] {
        appState.shineRecords.reversed()
    }

    private var progress: ForestTreeProgressSummary {
        ForestTreeCatalog.computeProgress(
            totalShineCount: appState.shineRecords.count,
            activeTreeIndex: selectedTreeIndex
        )
    }

    private var species: ForestSpeciesDescriptor {
        ForestTreeCatalog.species(forTreeIndex: progress.activeTreeIndex)
    }

    private var isMirrored: Bool {
        ForestTreeCatalog.isMirrored(treeIndex: progress.activeTreeIndex)
    }

    private var ecoMilestoneHint: String? {
        let c = progress.currentTreeStepCount
        if c >= ForestTreeCatalog.stepsPerTree { return nil }
        if c == 0 { return "休眠的种子永不枯萎，完成 1 小步就会发芽" }
        if c < 10 { return "再走 \(10 - c) 步 · 解锁\(species.eco1Label)" }
        if c < 25 { return "\(species.eco1Label)已就位 · 再 \(25 - c) 步点亮\(species.eco2Label)" }
        if c < 45 { return "\(species.eco2Label)已点亮 · 再 \(45 - c) 步迎来\(species.eco3Label)" }
        if c < 65 { return "\(species.eco3Label)已停驻 · 再 \(65 - c) 步备好\(species.eco4Label)" }
        if c < 85 { return "\(species.eco4Label)伴你左右 · 再 \(85 - c) 步落成\(species.eco5Label)" }
        return "森林五阶生态已齐聚 · \(species.eco5Label)温暖守护中"
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Layer 1: 中央树干 + 5 阶生态件 + 100 叶槽 Canvas 混合渲染舞台
                treeStageView(in: geo.size)

                // Layer 2: 纯植物莫兰迪花瓣轻绽放
                if burstId > 0 && !reduceMotion {
                    BotanicalPetalDewBurstLayer(burstId: burstId, isGrand: false)
                        .ignoresSafeArea()
                }

                // Layer 3: 顶部悬浮 HUD + 底部叶片气泡 & 「按住送一缕晨光」交互区
                VStack(spacing: 0) {
                    topHudSection
                        .padding(.top, 8)
                        .padding(.horizontal, 18)

                    Spacer()

                    bottomInteractionSection
                        .padding(.horizontal, 18)
                        .padding(.bottom, 14)
                }
            }
        }
        .background {
            // 全屏 1B+ 莫兰迪无描边群落双模底画（仅背景忽略安全区，HUD 自动避开灵动岛与状态栏）
            Image(isDark ? species.bgDarkAsset : species.bgLightAsset)
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .ignoresSafeArea()
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ui_snapshot_ready_growth_tree")
        #if DEBUG
        .onChange(of: appState.snapshotRenderEpoch) { _ in
            guard UISnapshotLaunchConfig.isEnabled else { return }
            let wantGallery = (UISnapshotLaunchConfig.scene == .forestGallery)
            if showGallery != wantGallery {
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) {
                    showGallery = wantGallery
                }
            }
        }
        #endif
        .sheet(isPresented: $showGallery) {
            ForestGallerySheet(
                totalShineCount: appState.shineRecords.count,
                activeTreeIndex: progress.activeTreeIndex
            ) { pickedIdx in
                selectedTreeIndex = pickedIdx
                selectedLeafInfo = nil
                showGallery = false
            }
            .liquidGlassSheet(detents: [.large], cornerRadius: 34)
        }
    }

    // MARK: - 树干、生态件与 100 叶槽混合舞台

    private func treeStageView(in screenSize: CGSize) -> some View {
        let stageW = screenSize.width * 0.94
        let stageH = screenSize.height * 0.60
        let slots = Array(ForestCanopyLayoutEngine.slots(forSpeciesId: species.id).prefix(progress.visibleLeafCount))
        let treeStartIdx = progress.activeTreeIndex * ForestTreeCatalog.stepsPerTree
        let records = chronologicalRecords
        let fgBrightness: Double = isDark ? -0.14 : 0.0

        return ZStack {
            // 树根接地柔雾影
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: isDark
                            ? [Color(hex: 0x060C09).opacity(0.56), Color.clear]
                            : [species.groundShadowPrimary.opacity(0.35), species.groundShadowSecondary.opacity(0.16), Color.clear],
                        center: .center,
                        startRadius: 6,
                        endRadius: stageW * 0.30
                    )
                )
                .frame(width: stageW * 0.56, height: 30)
                .position(x: stageW * 0.5, y: stageH * 0.935)
                .allowsHitTesting(false)

            // 树冠背后柔光晕
            if progress.visibleLeafCount > 0 {
                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                isDark ? Color(hex: 0x8ACEA8).opacity(0.14) : species.canopyGlowLight.opacity(0.54),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 10,
                            endRadius: stageW * 0.48
                        )
                    )
                    .frame(width: stageW * 0.94, height: stageH * 0.60)
                    .position(x: stageW * 0.5, y: stageH * 0.33)
                    .allowsHitTesting(false)
            }

            // 无描边干笔水粉树干骨架
            Image(species.trunkAsset)
                .resizable()
                .scaledToFit()
                .frame(width: stageW * 0.88, height: stageH * 0.90)
                .scaleEffect(x: isMirrored ? -1 : 1, y: 1)
                .opacity(progress.currentTreeStepCount == 0 ? 0.62 : 0.98)
                .brightness(fgBrightness)
                .position(x: stageW * 0.5, y: stageH * 0.52)
                .allowsHitTesting(false)

            // 生态 1（10 步）：苔藓野菌
            if progress.currentTreeStepCount >= 10 {
                Image("CanopyGrowthEcoMushrooms")
                    .resizable()
                    .scaledToFit()
                    .frame(width: min(96, stageW * 0.25))
                    .scaleEffect(x: isMirrored ? -1 : 1, y: 1)
                    .brightness(fgBrightness)
                    .position(x: stageW * (isMirrored ? 0.37 : 0.63), y: stageH * 0.91)
                    .allowsHitTesting(false)
            }

            // 生态 2（25 步）：青苔石灯
            if progress.currentTreeStepCount >= 25 {
                Image("CanopyGrowthEcoLantern")
                    .resizable()
                    .scaledToFit()
                    .frame(width: min(72, stageW * 0.18))
                    .scaleEffect(x: isMirrored ? -1 : 1, y: 1)
                    .brightness(isDark ? -0.06 : 0)
                    .position(x: stageW * (isMirrored ? 0.80 : 0.20), y: stageH * 0.86)
                    .allowsHitTesting(false)
            }

            // 100 槽位无描边叶簇 + 晨露花苞高速 120Hz Canvas 渲染（轻点任意叶片精准命中绑定 ShineRecord）
            Canvas { ctx, size in
                let leafResolved = ctx.resolve(Image(species.leafAsset))
                let dewResolved = ctx.resolve(Image("CanopyGrowthDewBlossom"))

                for slot in slots {
                    let mappedNx = isMirrored ? (1.0 - slot.nx) : slot.nx
                    let mappedAngle = isMirrored ? -slot.angle : slot.angle
                    let cx = size.width * mappedNx
                    let cy = size.height * slot.ny

                    var leafCtx = ctx
                    leafCtx.translateBy(x: cx, y: cy)
                    leafCtx.rotate(by: .degrees(mappedAngle))
                    let leafRect = CGRect(x: -slot.size * 0.5, y: -slot.size * 0.5, width: slot.size, height: slot.size)
                    leafCtx.draw(leafResolved, in: leafRect)

                    if slot.hasDewBlossom {
                        let dSize = slot.size * 0.44
                        let dRect = CGRect(x: slot.size * 0.06, y: -slot.size * 0.36, width: dSize, height: dSize)
                        leafCtx.draw(dewResolved, in: dRect)
                    }
                }
            }
            .brightness(fgBrightness)
            .contentShape(Rectangle())
            .gesture(
                SpatialTapGesture()
                    .onEnded { value in
                        handleStageTap(at: value.location, stageSize: CGSize(width: stageW, height: stageH), slots: slots, treeStartIdx: treeStartIdx, records: records)
                    }
            )

            // 生态 3（45 步）：枝头羽雀
            if progress.currentTreeStepCount >= 45 {
                let birdX: CGFloat = isMirrored
                    ? (species.id == 4 ? 0.39 : 0.28)
                    : (species.id == 4 ? 0.61 : 0.72)
                let birdY: CGFloat = species.id == 5 ? 0.16 : (species.id == 4 ? 0.20 : 0.22)
                Image("CanopyGrowthEcoBird")
                    .resizable()
                    .scaledToFit()
                    .frame(width: min(74, stageW * 0.19))
                    .scaleEffect(x: isMirrored ? -1 : 1, y: 1)
                    .brightness(fgBrightness)
                    .position(x: stageW * birdX, y: stageH * birdY)
                    .allowsHitTesting(false)
            }

            // 生态 4（65 步）：林间茶席
            if progress.currentTreeStepCount >= 65 {
                Image("CanopyGrowthEcoTeapot")
                    .resizable()
                    .scaledToFit()
                    .frame(width: min(82, stageW * 0.21))
                    .scaleEffect(x: isMirrored ? -1 : 1, y: 1)
                    .brightness(fgBrightness)
                    .position(x: stageW * (isMirrored ? 0.66 : 0.34), y: stageH * 0.90)
                    .allowsHitTesting(false)
            }

            // 生态 5（85 步）：暖灯营地
            if progress.currentTreeStepCount >= 85 {
                Image("CanopyGrowthEcoCamp")
                    .resizable()
                    .scaledToFit()
                    .frame(width: min(96, stageW * 0.24))
                    .scaleEffect(x: isMirrored ? -1 : 1, y: 1)
                    .brightness(isDark ? -0.05 : 0)
                    .position(x: stageW * (isMirrored ? 0.18 : 0.82), y: stageH * 0.885)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: stageW, height: stageH)
        .rotationEffect(.degrees((reduceMotion || UISnapshotLaunchConfig.isEnabled) ? 0 : (gentleBreeze ? 0.65 : -0.65)), anchor: .bottom)
        .animation((reduceMotion || UISnapshotLaunchConfig.isEnabled) ? .none : .easeInOut(duration: 5.2).repeatForever(autoreverses: true), value: gentleBreeze)
        .rotationEffect(.degrees((reduceMotion || UISnapshotLaunchConfig.isEnabled) ? 0 : shakeDeg), anchor: .bottom)
        .position(x: screenSize.width * 0.5, y: screenSize.height * 0.54)
        .onAppear {
            if !reduceMotion && !UISnapshotLaunchConfig.isEnabled {
                gentleBreeze = true
            }
        }
    }

    private func handleStageTap(
        at location: CGPoint,
        stageSize: CGSize,
        slots: [CanopyLeafSlot],
        treeStartIdx: Int,
        records: [ShineRecord]
    ) {
        // 反向查找最上层被点中的叶片
        for slot in slots.reversed() {
            let mappedNx = isMirrored ? (1.0 - slot.nx) : slot.nx
            let cx = stageSize.width * mappedNx
            let cy = stageSize.height * slot.ny
            let dist = hypot(location.x - cx, location.y - cy)
            if dist <= max(24, slot.size * 0.52) {
                SensoryFeedbackService.shared.lightTap()
                morningLightQuote = nil
                let globalIdx = treeStartIdx + slot.id
                let bound = globalIdx < records.count ? records[globalIdx] : nil
                withAnimation(BotanicalMotion.pressSpring) {
                    selectedLeafInfo = SelectedLeafRecord(stepIndexInTree: slot.id + 1, record: bound)
                }
                return
            }
        }

        // 未命中叶片时轻叩树干轻微摇曳
        SensoryFeedbackService.shared.treeTapResonance()
        selectedLeafInfo = nil
        if !reduceMotion {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.55)) { shakeDeg = 1.5 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.72)) { shakeDeg = 0 }
            }
        }
    }

    // MARK: - 顶部 HUD

    private var topHudSection: some View {
        VStack(spacing: 8) {
            ZStack {
                Text("微步成长树")
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundColor(hudInkPrimary)

                HStack {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(hudInkPrimary)
                            .frame(width: 38, height: 38)
                            .background(hudPillBg)
                            .clipShape(Circle())
                            .overlay(Circle().stroke(hudPillBorder, lineWidth: 1))
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.92))
                    .accessibilityLabel("关闭成长树")

                    Spacer()

                    Button {
                        SensoryFeedbackService.shared.selection()
                        showGallery = true
                    } label: {
                        Image(systemName: "square.grid.2x2")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(hudInkPrimary)
                            .frame(width: 38, height: 38)
                            .background(hudPillBg)
                            .clipShape(Circle())
                            .overlay(Circle().stroke(hudPillBorder, lineWidth: 1))
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.92))
                    .accessibilityLabel("打开我的森林图鉴")
                }
            }

            let title = ForestTreeCatalog.speciesTitle(forTreeIndex: progress.activeTreeIndex)
            let countText = "\(progress.currentTreeStepCount)/\(ForestTreeCatalog.stepsPerTree)"
            let pillText = progress.totalTreesCount > 1
                ? "第 \(progress.activeTreeIndex + 1)/\(progress.totalTreesCount) 棵 · \(title) · \(countText)"
                : "\(title) · \(progress.stageTitle) · \(countText)"

            HStack(spacing: 8) {
                if progress.totalTreesCount > 1 {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        selectedTreeIndex = max(0, progress.activeTreeIndex - 1)
                        selectedLeafInfo = nil
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(progress.activeTreeIndex > 0 ? hudInkPrimary : hudInkSecondary.opacity(0.35))
                    }
                    .disabled(progress.activeTreeIndex <= 0)
                }

                Text(pillText)
                    .font(.system(size: 12, weight: .bold))
                    .monospacedDigit()
                    .foregroundColor(hudInkPrimary)

                if progress.totalTreesCount > 1 {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        selectedTreeIndex = min(progress.totalTreesCount - 1, progress.activeTreeIndex + 1)
                        selectedLeafInfo = nil
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(progress.activeTreeIndex < progress.totalTreesCount - 1 ? hudInkPrimary : hudInkSecondary.opacity(0.35))
                    }
                    .disabled(progress.activeTreeIndex >= progress.totalTreesCount - 1)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6.5)
            .background(hudPillBg)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(hudPillBorder, lineWidth: 1))

            if let hint = ecoMilestoneHint {
                Text(hint)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(hudInkSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4.5)
                    .background(hudPillBg.opacity(0.92))
                    .clipShape(Capsule())
            } else {
                Text("圆满封存 · 已满 100 步")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.gold)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4.5)
                    .background(hudPillBg.opacity(0.92))
                    .clipShape(Capsule())
            }
        }
    }

    // MARK: - 底部叶片回看气泡 & 按住送一缕晨光

    private var bottomInteractionSection: some View {
        VStack(spacing: 10) {
            if let leaf = selectedLeafInfo {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(leaf.record.map { "第 \(leaf.stepIndexInTree) 片叶 · \($0.title)" } ?? "第 \(leaf.stepIndexInTree) 片叶")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(hudInkPrimary)
                            .lineLimit(1)
                        if let rec = leaf.record {
                            Text(formatRecordTime(rec.timestamp))
                                .font(.system(size: 11.5))
                                .foregroundColor(hudInkSecondary)
                        }
                    }
                    Spacer(minLength: 6)
                    if let rec = leaf.record {
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
                                appState.replayShineCelebration(record: rec, stepIndexInTree: leaf.stepIndexInTree)
                            }
                        } label: {
                            Text("重温庆祝")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(BotanicalTheme.onPrimary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(BotanicalTheme.primaryGradient)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(hudPillBg)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(hudPillBorder, lineWidth: 1))
                .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if let quote = morningLightQuote {
                Text(quote)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(hudInkPrimary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(hudPillBg)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(hudPillBorder, lineWidth: 1))
                    .transition(.opacity)
            }

            HStack(spacing: 10) {
                ChargeToShineButton(
                    label: "按住送一缕晨光",
                    chargingLabel: "晨光正在汇聚...",
                    completedLabel: "晨光已落入树冠",
                    allowQuickTapClose: false,
                    accentColor: isDark ? Color(hex: 0x3D8A66) : Color(hex: 0x1B5E42),
                    secondaryAccentColor: isDark ? Color(hex: 0x2A664B) : Color(hex: 0x347C5D),
                    borderColor: hudPillBorder,
                    textColor: .white,
                    chargingTextColor: isDark ? Color(hex: 0xFAF6EE) : Color(hex: 0x15241C),
                    onCharged: {
                        sendMorningLight()
                    },
                    onShortPressHint: {
                        withAnimation {
                            morningLightQuote = "长按 0.7 秒送晨光，或点右侧按钮直接展开精装收藏卡"
                        }
                    }
                )
                .frame(maxWidth: 214)

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                        Task { @MainActor in
                            let payload = await appState.celebrateFreely(
                                title: "送给成长树的一缕晨光",
                                sourceKind: .growthMorningLight,
                                emitSensory: true
                            )
                            appState.activeCelebration = payload
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "seal.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text("盖章卡")
                            .font(.system(size: 12.5, weight: .bold))
                    }
                    .foregroundColor(hudInkPrimary)
                    .padding(.horizontal, 13)
                    .frame(height: 48)
                    .background(hudPillBg)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(hudPillBorder, lineWidth: 1))
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                .accessibilityLabel("直接展开精装收藏卡盖章")
            }
        }
    }

    private func sendMorningLight() {
        selectedLeafInfo = nil
        let quote = Self.morningLightQuotes[quoteIdx % Self.morningLightQuotes.count]
        quoteIdx += 1
        withAnimation(BotanicalMotion.gentleFade) {
            morningLightQuote = quote
        }
        burstId += 1
        SensoryFeedbackService.shared.celebrateGrand(soundEnabled: appState.soundEnabled, soundPack: appState.soundPack)

        if !reduceMotion {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.55)) { shakeDeg = 1.5 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.72)) { shakeDeg = 0 }
            }
        }

        // 严格传 emitSensory: false，彻底消除双重爆音 Bug！
        Task { @MainActor in
            _ = await appState.celebrateFreely(
                title: "送给成长树的一缕晨光",
                sourceKind: .growthMorningLight,
                emitSensory: false
            )
        }
    }

    private func formatRecordTime(_ timestampMs: Int64) -> String {
        let date = Date(timeIntervalSince1970: Double(timestampMs) / 1000.0)
        if Calendar.current.isDateInToday(date) {
            return "今天 \(Self.todayTimeFormatter.string(from: date))"
        }
        return Self.recordDateFormatter.string(from: date)
    }
}

/// 双模我的森林图鉴弹窗（展示全部 6 大森境群落与当前已解锁进度）
private struct ForestGallerySheet: View {
    let totalShineCount: Int
    let activeTreeIndex: Int
    let onSelectTree: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }
    private var unlockedTreesCount: Int {
        max(1, (max(1, totalShineCount) + ForestTreeCatalog.stepsPerTree - 1) / ForestTreeCatalog.stepsPerTree)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(0..<max(6, unlockedTreesCount), id: \.self) { idx in
                        let sp = ForestTreeCatalog.species(forTreeIndex: idx)
                        let unlocked = idx < unlockedTreesCount
                        let stepsInThis = unlocked ? min(ForestTreeCatalog.stepsPerTree, max(0, totalShineCount - idx * ForestTreeCatalog.stepsPerTree)) : 0
                        let isCurrent = idx == activeTreeIndex

                        Button {
                            guard unlocked else { return }
                            SensoryFeedbackService.shared.selection()
                            onSelectTree(idx)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                ZStack(alignment: .topTrailing) {
                                    Image(isDark ? sp.bgDarkAsset : sp.bgLightAsset)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(height: 98)
                                        .frame(maxWidth: .infinity)
                                        .clipped()
                                        .opacity(unlocked ? 1.0 : 0.42)

                                    Text(unlocked ? "\(stepsInThis)/100" : "待解锁")
                                        .font(.system(size: 10.5, weight: .bold))
                                        .monospacedDigit()
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Color(hex: 0x121C17).opacity(0.64))
                                        .clipShape(Capsule())
                                        .padding(7)
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(ForestTreeCatalog.speciesTitle(forTreeIndex: idx))
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(BotanicalTheme.textPrimary)
                                    Text(sp.biomeTagline)
                                        .font(.system(size: 11))
                                        .foregroundColor(BotanicalTheme.textSecondary)
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 4)
                            }
                            .padding(8)
                            .background(BotanicalTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(isCurrent ? BotanicalTheme.primary : BotanicalTheme.border, lineWidth: isCurrent ? 2 : 1)
                            )
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                        .disabled(!unlocked)
                    }
                }
                .padding(18)
            }
            .background(BotanicalTheme.canvas.ignoresSafeArea())
            .navigationTitle("我的森林图鉴")
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ui_snapshot_ready_gallery")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundColor(BotanicalTheme.primary)
                }
            }
        }
    }
}
