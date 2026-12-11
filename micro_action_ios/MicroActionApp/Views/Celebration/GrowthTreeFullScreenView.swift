import SwiftUI

/// 180 步 6 群落无描边成长树全屏视图
/// - 1 步 = 1 叶（180 步圆满封存并解锁下一群落，休眠永不枯萎，并保护老用户历史已解锁树木）
/// - 三层混合 120Hz Canvas 渲染（背景双模群落原画 + 无描边树干/5 阶生态件/复活专属水彩动物/可互动小圆雀 + 180 叶槽 Canvas 命中回看）
/// - 消除双重爆音 Bug（按住送一缕晨光仅触发单次感官反馈，emitSensory: false），并接入每日首缕晨光防刷步保护
struct GrowthTreeFullScreenView: View {
    var initialShowGallery: Bool = false

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var motionService = MotionTiltService.shared

    @State private var selectedTreeIndex: Int? = nil
    @State private var showGallery: Bool
    @State private var selectedLeafInfo: SelectedLeafRecord? = nil
    @State private var morningLightQuote: String? = nil
    @State private var buddyChatterText: String? = nil
    @State private var birdCheerActive: Bool = false
    @State private var birdBobbing: Bool = false
    @State private var shakeDeg: Double = 0
    @State private var gentleBreeze: Bool = false
    @State private var quoteIdx: Int = 0
    @State private var burstId: Int = 0
    @State private var mascotChatterTask: Task<Void, Never>? = nil
    @State private var isMotionRetained: Bool = false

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

    private static let birdChatterLines: [String] = [
        "啾，今天把难事拆小一寸，就已经很厉害啦！",
        "不着急不着急，慢慢走着也一样在森林里长叶子呢。",
        "拍拍翅膀给你打气，别忘记偶尔捧起热茶歇三分钟呀。"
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
            activeTreeIndex: selectedTreeIndex,
            legacyUnlockedTreeFloor: appState.legacyUnlockedTreeFloor
        )
    }

    private var species: ForestSpeciesDescriptor {
        ForestTreeCatalog.species(forTreeIndex: progress.activeTreeIndex)
    }

    private var isMirrored: Bool {
        ForestTreeCatalog.isMirrored(treeIndex: progress.activeTreeIndex)
    }

    private var journalSnapshot: FieldJournalSnapshot {
        FieldJournalEngine.buildSnapshot(
            shineRecords: appState.shineRecords,
            plans: appState.plans,
            habits: appState.habits,
            anchors: appState.anchors,
            collectedFortuneIds: appState.collectedFortuneIds
        )
    }

    private var equippedToken: BirdKeepsakeToken? {
        guard let id = appState.equippedBirdTokenId else { return nil }
        return journalSnapshot.tokens.first(where: { $0.id == id && $0.isUnlocked })
    }

    private var ecoMilestoneHint: String? {
        let thresholds = ForestTreeCatalog.ecoMilestoneThresholds
        let t1 = thresholds.count > 0 ? thresholds[0] : 18
        let t2 = thresholds.count > 1 ? thresholds[1] : 45
        let t3 = thresholds.count > 2 ? thresholds[2] : 80
        let t4 = thresholds.count > 3 ? thresholds[3] : 120
        let t5 = thresholds.count > 4 ? thresholds[4] : 155
        let c = progress.currentTreeStepCount
        if c >= ForestTreeCatalog.stepsPerTree { return nil }
        if c == 0 { return "休眠的种子永不枯萎，完成 1 小步就会发芽" }
        if c < t1 { return "再走 \(t1 - c) 步 · 解锁\(species.eco1Label)" }
        if c < t2 { return "\(species.eco1Label)已就位 · 再 \(t2 - c) 步点亮\(species.eco2Label)" }
        if c < t3 { return "\(species.eco2Label)已点亮 · 再 \(t3 - c) 步迎来\(species.eco3Label)" }
        if c < t4 { return "\(species.eco3Label)已停驻 · 再 \(t4 - c) 步备好\(species.eco4Label)" }
        if c < t5 { return "\(species.eco4Label)伴你左右 · 再 \(t5 - c) 步落成\(species.eco5Label)" }
        return "森林五阶生态已齐聚 · 再 \(ForestTreeCatalog.stepsPerTree - c) 步圆满生命树"
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Layer 1: 中央树干 + 5 阶生态件 + 复活群落水彩动物 + 互动小圆雀 + 180 叶槽 Canvas 舞台
                treeStageView(in: geo.size)

                // Layer 2: 纯植物莫兰迪花瓣轻绽放
                if burstId > 0 && !reduceMotion {
                    BotanicalPetalDewBurstLayer(burstId: burstId, isGrand: false)
                        .ignoresSafeArea()
                }

                // Layer 3: 顶部悬浮 HUD + 底部气泡 & 晨光交互区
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
            let isStatic = reduceMotion || UISnapshotLaunchConfig.isEnabled
            let bgTilt: CGSize = isStatic ? CGSize.zero : motionService.tilt
            Image(isDark ? species.bgDarkAsset : species.bgLightAsset)
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .scaleEffect(isStatic ? 1.0 : 1.08)
                .offset(x: -bgTilt.width * 8.5, y: -bgTilt.height * 5.2)
                .ignoresSafeArea()
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ui_snapshot_ready_growth_tree")
        .onAppear {
            #if DEBUG
            if UISnapshotLaunchConfig.isEnabled { return }
            #endif
            if !reduceMotion && !isMotionRetained {
                isMotionRetained = true
                motionService.retain()
                motionService.recalibrate()
            }
        }
        .onDisappear {
            mascotChatterTask?.cancel()
            mascotChatterTask = nil
            if isMotionRetained {
                isMotionRetained = false
                motionService.release()
            }
        }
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
                activeTreeIndex: progress.activeTreeIndex,
                legacyUnlockedTreeFloor: appState.legacyUnlockedTreeFloor
            ) { pickedIdx in
                selectedTreeIndex = pickedIdx
                selectedLeafInfo = nil
                showGallery = false
            }
            .environmentObject(appState)
            .liquidGlassSheet(detents: [.large], cornerRadius: 34)
        }
    }

    // MARK: - 树干、生态件、专属动物与 180 叶槽混合舞台

    private func treeStageView(in screenSize: CGSize) -> some View {
        let stageW = screenSize.width * 0.94
        let stageH = screenSize.height * 0.60
        let slots = Array(ForestCanopyLayoutEngine.slots(forSpeciesId: species.id).prefix(progress.visibleLeafCount))
        let treeStartIdx = progress.activeTreeIndex * ForestTreeCatalog.stepsPerTree
        let records = chronologicalRecords
        let fgBrightness: Double = isDark ? -0.14 : 0.0
        let thresholds = ForestTreeCatalog.ecoMilestoneThresholds
        let t1 = thresholds.count > 0 ? thresholds[0] : 18
        let t2 = thresholds.count > 1 ? thresholds[1] : 45
        let t3 = thresholds.count > 2 ? thresholds[2] : 80
        let t4 = thresholds.count > 3 ? thresholds[3] : 120
        let t5 = thresholds.count > 4 ? thresholds[4] : 155

        let isStatic = reduceMotion || UISnapshotLaunchConfig.isEnabled
        let snap: MotionSnapshot = isStatic ? MotionSnapshot.zero : motionService.snapshot
        let tilt = snap.tilt
        let sway = snap.swayImpulse
        let fgParallaxX = tilt.width * 5.8
        let fgParallaxY = tilt.height * 2.2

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

            // 生态 1：苔藓野菌
            if progress.currentTreeStepCount >= t1 {
                Image("CanopyGrowthEcoMushrooms")
                    .resizable()
                    .scaledToFit()
                    .frame(width: min(92, stageW * 0.24))
                    .scaleEffect(x: isMirrored ? -1 : 1, y: 1)
                    .brightness(fgBrightness)
                    .position(x: stageW * (isMirrored ? 0.36 : 0.64), y: stageH * 0.91)
                    .allowsHitTesting(false)
            }

            // 生态 2：青苔石灯
            if progress.currentTreeStepCount >= t2 {
                Image("CanopyGrowthEcoLantern")
                    .resizable()
                    .scaledToFit()
                    .frame(width: min(70, stageW * 0.175))
                    .scaleEffect(x: isMirrored ? -1 : 1, y: 1)
                    .brightness(isDark ? -0.06 : 0)
                    .position(x: stageW * (isMirrored ? 0.80 : 0.20), y: stageH * 0.86)
                    .allowsHitTesting(false)
            }

            // 180 槽位无描边叶簇 + 晨露花苞高速 120Hz Canvas 渲染（轻点任意叶片精准命中绑定 ShineRecord）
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

            // 生态 3：枝头羽雀
            if progress.currentTreeStepCount >= t3 {
                let birdX: CGFloat = isMirrored
                    ? (species.id == 4 ? 0.39 : 0.28)
                    : (species.id == 4 ? 0.61 : 0.72)
                let birdY: CGFloat = species.id == 5 ? 0.16 : (species.id == 4 ? 0.20 : 0.22)
                Image("CanopyGrowthEcoBird")
                    .resizable()
                    .scaledToFit()
                    .frame(width: min(72, stageW * 0.18))
                    .scaleEffect(x: isMirrored ? -1 : 1, y: 1)
                    .brightness(fgBrightness)
                    .position(x: stageW * birdX, y: stageH * birdY)
                    .allowsHitTesting(false)
            }

            // 生态 4：林间茶席
            if progress.currentTreeStepCount >= t4 {
                Image("CanopyGrowthEcoTeapot")
                    .resizable()
                    .scaledToFit()
                    .frame(width: min(80, stageW * 0.20))
                    .scaleEffect(x: isMirrored ? -1 : 1, y: 1)
                    .brightness(fgBrightness)
                    .position(x: stageW * (isMirrored ? 0.68 : 0.32), y: stageH * 0.90)
                    .allowsHitTesting(false)
            }

            // 生态 5：暖灯营地
            if progress.currentTreeStepCount >= t5 {
                Image("CanopyGrowthEcoCamp")
                    .resizable()
                    .scaledToFit()
                    .frame(width: min(92, stageW * 0.23))
                    .scaleEffect(x: isMirrored ? -1 : 1, y: 1)
                    .brightness(isDark ? -0.05 : 0)
                    .position(x: stageW * (isMirrored ? 0.17 : 0.83), y: stageH * 0.88)
                    .allowsHitTesting(false)
            }

            // 树根侧畔 1：复活当前群落水彩动物（松鼠 / 樱花兔 / 赤狐 / 梅花鹿 / 熊猫 / 小白鸥，近景视差层）
            Button {
                SensoryFeedbackService.shared.lightTap()
                showChatter("\(species.animalName)：今天也安安心心陪你在「\(species.displayName)」慢步呀。")
            } label: {
                Image(species.animalAsset)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: min(84, stageW * 0.22), height: min(84, stageW * 0.22))
                    .brightness(isDark ? -0.06 : 0)
                    .shadow(color: Color.black.opacity(isDark ? 0.34 : 0.14), radius: 8, x: -tilt.width * 3.0, y: 4)
                    .offset(y: (birdBobbing && !isStatic) ? -2.5 : 0)
            }
            .buttonStyle(.plain)
            .offset(x: fgParallaxX, y: fgParallaxY)
            .position(x: stageW * (isMirrored ? 0.72 : 0.27), y: stageH * 0.86)
            .accessibilityLabel("\(species.animalName)，轻点打招呼")

            // 树根侧畔 2：120Hz 活态小圆雀伙伴（自主待机 + 轻点触发扑棱彩蛋与鼓掌互动 + 信物徽章，近景视差层）
            ZStack(alignment: .topTrailing) {
                LivingCanopyBirdView(
                    performance: birdCheerActive ? .cheerClap : .idleCompanion,
                    size: min(82, stageW * 0.21),
                    isStaticExport: false,
                    enableTickleEgg: true,
                    showGroundShadow: true,
                    onTapBird: {
                        let idx = quoteIdx % Self.birdChatterLines.count
                        quoteIdx += 1
                        showChatter(Self.birdChatterLines[idx])
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.56)) {
                            birdCheerActive = true
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.85) {
                            withAnimation(.easeOut(duration: 0.24)) {
                                birdCheerActive = false
                            }
                        }
                    }
                )

                if let token = equippedToken {
                    ZStack {
                        Circle()
                            .fill(Color(hex: token.tintHex))
                            .frame(width: 24, height: 24)
                            .overlay(Circle().stroke(Color.white.opacity(0.92), lineWidth: 1.3))
                        Image(systemName: token.badgeSymbol)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .offset(x: 4, y: -2)
                    .allowsHitTesting(false)
                }
            }
            .offset(x: fgParallaxX, y: fgParallaxY)
            .position(x: stageW * (isMirrored ? 0.22 : 0.78), y: stageH * 0.865)
            .accessibilityLabel("小圆雀伙伴，轻点互动鼓掌")
        }
        .frame(width: stageW, height: stageH)
        .rotationEffect(.degrees(isStatic ? 0 : ((gentleBreeze ? 0.65 : -0.65) + Double(sway.width) * 2.8)), anchor: .bottom)
        .animation(isStatic ? .none : .easeInOut(duration: 5.2).repeatForever(autoreverses: true), value: gentleBreeze)
        .rotationEffect(.degrees(isStatic ? 0 : shakeDeg), anchor: .bottom)
        .offset(x: tilt.width * 7.2 + sway.width * 4.5, y: tilt.height * 3.8)
        .position(x: screenSize.width * 0.5, y: screenSize.height * 0.54)
        .onAppear {
            if !reduceMotion && !UISnapshotLaunchConfig.isEnabled {
                gentleBreeze = true
                withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
                    birdBobbing = true
                }
            }
        }
    }

    private func showChatter(_ message: String) {
        selectedLeafInfo = nil
        morningLightQuote = nil
        mascotChatterTask?.cancel()
        withAnimation(BotanicalMotion.gentleFade) {
            buddyChatterText = message
        }
        mascotChatterTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_200_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.22)) {
                buddyChatterText = nil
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
        for slot in slots.reversed() {
            let mappedNx = isMirrored ? (1.0 - slot.nx) : slot.nx
            let cx = stageSize.width * mappedNx
            let cy = stageSize.height * slot.ny
            let dist = hypot(location.x - cx, location.y - cy)
            if dist <= max(24, slot.size * 0.52) {
                SensoryFeedbackService.shared.lightTap()
                morningLightQuote = nil
                buddyChatterText = nil
                let globalIdx = treeStartIdx + slot.id
                let bound = globalIdx < records.count ? records[globalIdx] : nil
                withAnimation(BotanicalMotion.pressSpring) {
                    selectedLeafInfo = SelectedLeafRecord(stepIndexInTree: slot.id + 1, record: bound)
                }
                return
            }
        }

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
                        HStack(spacing: 5) {
                            Image(systemName: "book.closed.fill")
                                .font(.system(size: 13.5, weight: .bold))
                            Text("博物志")
                                .font(.system(size: 12.5, weight: .bold))
                        }
                        .foregroundColor(hudInkPrimary)
                        .padding(.horizontal, 11)
                        .frame(height: 38)
                        .background(hudPillBg)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(hudPillBorder, lineWidth: 1))
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.92))
                    .accessibilityLabel("打开森境博物志图鉴")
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
                Text("当前已达 \(ForestTreeCatalog.stepsPerTree) 步圆满封存 · 可切换下一森境群落")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(isDark ? Color(hex: 0xF0D284) : Color(hex: 0x8F5B18))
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
                        ArtisanEditorialPillButton(
                            title: "重温庆祝",
                            preset: .compactSeal,
                            tilt: motionService.tilt
                        ) {
                            SensoryFeedbackService.shared.lightTap()
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
                                appState.replayShineCelebration(record: rec, stepIndexInTree: leaf.stepIndexInTree)
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(hudPillBg)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(hudPillBorder, lineWidth: 1))
                .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if let chatter = buddyChatterText {
                Text(chatter)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(hudInkPrimary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(hudPillBg)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(hudPillBorder, lineWidth: 1))
                    .transition(.opacity)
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
                let creditedToday = appState.hasCreditedMorningLightToday
                ChargeToShineButton(
                    label: creditedToday ? "按住抱抱自己" : "按住送一缕晨光",
                    chargingLabel: creditedToday ? "正在抱抱此刻..." : "晨光正在汇聚...",
                    completedLabel: creditedToday ? "已抱抱今天走路的自己" : "今日晨光已记步",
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
                            morningLightQuote = creditedToday
                                ? "今日首缕晨光已入树（防刷每日计 1 步），长按仍可随时抱抱自己"
                                : "长按 0.7 秒送出今日首缕晨光（每日首次记 +1 叶），或点右钮盖章留念"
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
        buddyChatterText = nil
        let alreadyCredited = appState.hasCreditedMorningLightToday
        let quote = alreadyCredited
            ? "今天的首缕晨光已记入树冠，此刻继续抱抱还在路上的自己。"
            : Self.morningLightQuotes[quoteIdx % Self.morningLightQuotes.count]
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

// MARK: - 「森境博物志」4 分段手帐图鉴

private enum FieldJournalSegment: Int, CaseIterable, Identifiable {
    case biomes = 0
    case visitorsAndTokens = 1
    case fortunes = 2
    case postcardsAndSpecimens = 3

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .biomes: return "森境群落"
        case .visitorsAndTokens: return "访客信物"
        case .fortunes: return "四季签"
        case .postcardsAndSpecimens: return "明信片"
        }
    }
}

/// 4 分段「森境博物志」全量图鉴弹窗（保留 `ui_snapshot_ready_gallery`）
private struct ForestGallerySheet: View {
    let totalShineCount: Int
    let activeTreeIndex: Int
    let legacyUnlockedTreeFloor: Int
    let onSelectTree: (Int) -> Void

    @EnvironmentObject private var appState: AppState
    @ObservedObject private var motionService = MotionTiltService.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var segment: FieldJournalSegment = .biomes
    @State private var selectedFortune: MicroFortuneSlip? = nil
    @State private var flippedSpecimenIds: Set<String> = []
    @State private var isMotionRetained: Bool = false

    private var isDark: Bool { colorScheme == .dark }

    private var progress: ForestTreeProgressSummary {
        ForestTreeCatalog.computeProgress(
            totalShineCount: totalShineCount,
            activeTreeIndex: activeTreeIndex,
            legacyUnlockedTreeFloor: legacyUnlockedTreeFloor
        )
    }

    private var snapshot: FieldJournalSnapshot {
        FieldJournalEngine.buildSnapshot(
            shineRecords: appState.shineRecords,
            plans: appState.plans,
            habits: appState.habits,
            anchors: appState.anchors,
            collectedFortuneIds: appState.collectedFortuneIds
        )
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                segmentBar
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)

                ScrollView {
                    switch segment {
                    case .biomes:
                        biomesSection
                    case .visitorsAndTokens:
                        visitorsAndTokensSection
                    case .fortunes:
                        fortunesSection
                    case .postcardsAndSpecimens:
                        postcardsAndSpecimensSection
                    }
                }
            }
            .background(BotanicalTheme.canvas.ignoresSafeArea())
            .navigationTitle("森境博物志")
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ui_snapshot_ready_gallery")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundColor(BotanicalTheme.primary)
                }
            }
            .onAppear {
                #if DEBUG
                if UISnapshotLaunchConfig.isEnabled { return }
                #endif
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
            .sheet(item: $selectedFortune) { slip in
                FortuneDetailModalCard(slip: slip)
                    .presentationDetents([.medium])
            }
        }
    }

    private var segmentBar: some View {
        HStack(spacing: 6) {
            ForEach(FieldJournalSegment.allCases) { item in
                let isSelected = (segment == item)
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.easeInOut(duration: 0.18)) {
                        segment = item
                    }
                } label: {
                    Text(item.title)
                        .font(.system(size: 12.5, weight: isSelected ? .bold : .semibold))
                        .foregroundColor(isSelected ? .white : BotanicalTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(isSelected ? BotanicalTheme.primary : BotanicalTheme.surface)
                        )
                        .overlay(
                            Capsule()
                                .stroke(isSelected ? Color.clear : BotanicalTheme.border, lineWidth: 0.9)
                        )
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
            }
        }
    }

    // MARK: 1. 森境群落（180 步 + 复活动物 + 3D 物理倾斜烫金光泽）

    private var biomesSection: some View {
        let unlockedTrees = progress.totalTreesCount
        let count = max(6, unlockedTrees)
        let tiltX = reduceMotion ? 0 : Double(motionService.tilt.width)
        let tiltY = reduceMotion ? 0 : Double(motionService.tilt.height)

        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach(0..<count, id: \.self) { idx in
                let sp = ForestTreeCatalog.species(forTreeIndex: idx)
                let unlocked = idx < unlockedTrees
                let stepsInThis = unlocked ? min(ForestTreeCatalog.stepsPerTree, max(0, totalShineCount - idx * ForestTreeCatalog.stepsPerTree)) : 0
                let isCurrent = idx == activeTreeIndex
                let isCompleted = stepsInThis >= ForestTreeCatalog.stepsPerTree

                Button {
                    guard unlocked else { return }
                    SensoryFeedbackService.shared.selection()
                    onSelectTree(idx)
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        ZStack {
                            Image(isDark ? sp.bgDarkAsset : sp.bgLightAsset)
                                .resizable()
                                .scaledToFill()
                                .frame(height: 102)
                                .frame(maxWidth: .infinity)
                                .clipped()
                                .opacity(unlocked ? 1.0 : 0.42)

                            // 烫金物理倾斜反光层（仅已解锁群落显示）
                            if unlocked {
                                LinearGradient(
                                    colors: [
                                        Color.clear,
                                        Color(hex: isCompleted ? 0xF3D487 : 0xFFFFFF).opacity(isCompleted ? 0.24 : 0.12),
                                        Color.clear
                                    ],
                                    startPoint: UnitPoint(x: 0.2 + tiltX * 0.35, y: 0.1 + tiltY * 0.25),
                                    endPoint: UnitPoint(x: 0.8 + tiltX * 0.35, y: 0.9 + tiltY * 0.25)
                                )
                                .allowsHitTesting(false)
                            }

                            VStack {
                                HStack {
                                    Spacer()
                                    Text(unlocked ? "\(stepsInThis)/\(ForestTreeCatalog.stepsPerTree)" : "待解锁")
                                        .font(.system(size: 10.5, weight: .bold))
                                        .monospacedDigit()
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Color(hex: 0x121C17).opacity(0.68))
                                        .clipShape(Capsule())
                                }
                                Spacer()
                                HStack {
                                    Image(sp.animalAsset)
                                        .resizable()
                                        .interpolation(.high)
                                        .scaledToFit()
                                        .frame(width: 40, height: 40)
                                        .opacity(unlocked ? 1.0 : 0.35)
                                    Spacer()
                                }
                            }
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
                            .stroke(
                                isCurrent ? BotanicalTheme.primary : (isCompleted ? BotanicalTheme.gold.opacity(0.75) : BotanicalTheme.border),
                                lineWidth: isCurrent ? 2 : 1
                            )
                    )
                    .rotation3DEffect(.degrees(unlocked ? tiltY * -2.2 : 0), axis: (x: 1, y: 0, z: 0))
                    .rotation3DEffect(.degrees(unlocked ? tiltX * 2.5 : 0), axis: (x: 0, y: 1, z: 0))
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                .disabled(!unlocked)
            }
        }
        .padding(16)
    }

    // MARK: 2. 访客与可佩戴信物

    private var visitorsAndTokensSection: some View {
        let data = snapshot
        return VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("小圆雀信物匣")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Spacer()
                    Text("已解锁 \(data.unlockedTokenCount)/\(data.tokens.count)")
                        .font(.system(size: 12, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(BotanicalTheme.primary)
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(data.tokens) { token in
                        let isEquipped = (appState.equippedBirdTokenId == token.id && token.isUnlocked)
                        Button {
                            guard token.isUnlocked else { return }
                            SensoryFeedbackService.shared.lightTap()
                            appState.selectEquippedBirdToken(isEquipped ? nil : token.id)
                        } label: {
                            VStack(spacing: 6) {
                                ZStack {
                                    Circle()
                                        .fill(Color(hex: token.tintHex).opacity(token.isUnlocked ? 0.16 : 0.06))
                                        .frame(width: 40, height: 40)
                                    Image(systemName: token.badgeSymbol)
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundColor(token.isUnlocked ? Color(hex: token.tintHex) : BotanicalTheme.textHint.opacity(0.45))
                                }
                                Text(token.name)
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundColor(token.isUnlocked ? BotanicalTheme.textPrimary : BotanicalTheme.textHint)
                                    .lineLimit(1)
                                Text(isEquipped ? "已佩戴" : (token.isUnlocked ? "点击佩戴" : token.unlockHint))
                                    .font(.system(size: 9.5))
                                    .foregroundColor(isEquipped ? BotanicalTheme.primary : BotanicalTheme.textSecondary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.center)
                            }
                            .padding(.vertical, 9)
                            .padding(.horizontal, 6)
                            .frame(maxWidth: .infinity, minHeight: 102)
                            .background(BotanicalTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(isEquipped ? BotanicalTheme.primary : BotanicalTheme.border, lineWidth: isEquipped ? 1.8 : 0.9)
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(!token.isUnlocked)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("森境情境访客")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Spacer()
                    Text("已来访 \(data.unlockedVisitorCount)/\(data.visitors.count)")
                        .font(.system(size: 12, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(BotanicalTheme.primary)
                }

                ForEach(data.visitors) { visitor in
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(BotanicalTheme.primarySoft.opacity(visitor.isUnlocked ? 0.85 : 0.35))
                                .frame(width: 52, height: 52)
                            if let asset = visitor.assetName {
                                Image(asset)
                                    .resizable()
                                    .interpolation(.high)
                                    .scaledToFit()
                                    .frame(width: 42, height: 42)
                                    .opacity(visitor.isUnlocked ? 1.0 : 0.32)
                            } else {
                                Image(systemName: visitor.symbolName)
                                    .font(.system(size: 20, weight: .semibold))
                                    .foregroundColor(visitor.isUnlocked ? BotanicalTheme.primary : BotanicalTheme.textHint)
                            }
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text(visitor.name)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                Text(visitor.title)
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.primary)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(BotanicalTheme.primarySoft)
                                    .clipShape(Capsule())
                                Spacer()
                                Text(visitor.isUnlocked ? "已来访" : "\(min(visitor.progressCurrent, visitor.progressTarget))/\(visitor.progressTarget)")
                                    .font(.system(size: 10.5, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundColor(visitor.isUnlocked ? BotanicalTheme.primary : BotanicalTheme.textHint)
                            }

                            Text(visitor.isUnlocked ? visitor.story : visitor.requirementText)
                                .font(.system(size: 11.5))
                                .foregroundColor(BotanicalTheme.textSecondary)
                                .lineLimit(2)

                            if !visitor.isUnlocked {
                                GeometryReader { g in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(BotanicalTheme.border)
                                        Capsule()
                                            .fill(BotanicalTheme.primary)
                                            .frame(width: max(0, g.size.width * CGFloat(visitor.progressRatio)))
                                    }
                                }
                                .frame(height: 4)
                            }
                        }
                    }
                    .padding(11)
                    .background(BotanicalTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 0.9))
                }
            }
        }
        .padding(16)
    }

    // MARK: 3. 48 张四季松弛签集邮册

    private var fortunesSection: some View {
        let collected = appState.collectedFortuneIds
        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("四季松弛签集邮册")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Text("已收集 \(collected.count)/\(CelebrationLibrary.fortuneSlips.count)")
                    .font(.system(size: 12, weight: .bold))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.primary)
            }

            ForEach(CelebrationLibrary.fortuneSeasons, id: \.self) { season in
                let slips = CelebrationLibrary.fortuneSlips.filter { $0.season == season }
                VStack(alignment: .leading, spacing: 8) {
                    Text(season)
                        .font(.system(size: 13.5, weight: .heavy, design: .serif))
                        .foregroundColor(BotanicalTheme.textPrimary)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(slips) { slip in
                            let isCollected = collected.contains(slip.id)
                            Button {
                                guard isCollected else { return }
                                SensoryFeedbackService.shared.lightTap()
                                selectedFortune = slip
                            } label: {
                                VStack(spacing: 5) {
                                    HStack {
                                        Text(slip.rarity.badgeText)
                                            .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                                            .foregroundColor(isCollected ? BotanicalTheme.warning : BotanicalTheme.textHint)
                                            .padding(.horizontal, 5.5)
                                            .padding(.vertical, 1.5)
                                            .background((isCollected ? BotanicalTheme.gold : BotanicalTheme.border).opacity(0.22))
                                            .clipShape(Capsule())
                                        Spacer()
                                    }

                                    Text(isCollected ? slip.signTitle : "待遇拾")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(isCollected ? BotanicalTheme.textPrimary : BotanicalTheme.textHint)
                                        .lineLimit(1)

                                    Text(isCollected ? slip.yiText : "完成微步抽取")
                                        .font(.system(size: 9.5))
                                        .foregroundColor(BotanicalTheme.textSecondary)
                                        .lineLimit(2)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(9)
                                .frame(minHeight: 82)
                                .background(BotanicalTheme.surface.opacity(isCollected ? 1.0 : 0.55))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(
                                            isCollected ? BotanicalTheme.gold.opacity(0.55) : BotanicalTheme.border,
                                            style: isCollected ? StrokeStyle(lineWidth: 1.0) : StrokeStyle(lineWidth: 0.9, dash: [3, 2.5])
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(!isCollected)
                        }
                    }
                }
            }
        }
        .padding(16)
    }

    // MARK: 4. 24 跨天真实回忆明信片 + 18 种奇叶标本（3D 翻面）

    private var postcardsAndSpecimensSection: some View {
        let data = snapshot
        return VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("跨天森境明信片")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Spacer()
                    Text("已寄出 \(data.unlockedPostcardCount)/\(data.postcards.count)")
                        .font(.system(size: 12, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(BotanicalTheme.primary)
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(data.postcards) { pc in
                        let sp = ForestTreeCatalog.species(forTreeIndex: pc.biomeIndex)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("第 \(pc.dayIndex) 日 · \(pc.seasonLabel)")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(pc.isUnlocked ? BotanicalTheme.primary : BotanicalTheme.textHint)
                                Spacer()
                                if pc.isUnlocked {
                                    Text("+\(pc.stepCountThatDay)步")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .monospacedDigit()
                                        .foregroundColor(BotanicalTheme.warning)
                                }
                            }

                            if pc.isUnlocked {
                                Text(pc.featuredActionTitle ?? sp.displayName)
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .lineLimit(1)
                                Text(pc.dateText ?? "")
                                    .font(.system(size: 10))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                            } else {
                                Text("待邮寄的森林晨信")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textHint)
                                Text("多走过 1 个日常日子解锁")
                                    .font(.system(size: 10))
                                    .foregroundColor(BotanicalTheme.textHint)
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)
                        .background(BotanicalTheme.surface.opacity(pc.isUnlocked ? 1.0 : 0.55))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(pc.isUnlocked ? BotanicalTheme.border : BotanicalTheme.border.opacity(0.6), lineWidth: 1)
                        )
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("18 种奇叶标本")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Spacer()
                    Text("已压制 \(data.unlockedSpecimenCount)/\(data.specimens.count)")
                        .font(.system(size: 12, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(BotanicalTheme.primary)
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(data.specimens) { item in
                        let isFlipped = flippedSpecimenIds.contains(item.id) && item.isUnlocked
                        Button {
                            guard item.isUnlocked else { return }
                            SensoryFeedbackService.shared.lightTap()
                            withAnimation(reduceMotion ? .none : .spring(response: 0.36, dampingFraction: 0.78)) {
                                if isFlipped {
                                    flippedSpecimenIds.remove(item.id)
                                } else {
                                    flippedSpecimenIds.insert(item.id)
                                }
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                if isFlipped {
                                    Text("标本手记")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(Color(hex: item.tintHex))
                                    Text(item.fieldNote)
                                        .font(.system(size: 11))
                                        .foregroundColor(BotanicalTheme.textPrimary)
                                        .lineSpacing(2)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                } else {
                                    HStack {
                                        Image(systemName: item.symbolName)
                                            .font(.system(size: 16, weight: .bold))
                                            .foregroundColor(item.isUnlocked ? Color(hex: item.tintHex) : BotanicalTheme.textHint.opacity(0.45))
                                        Spacer()
                                        Text(item.isUnlocked ? "轻点翻面" : "未收录")
                                            .font(.system(size: 9.5, weight: .semibold))
                                            .foregroundColor(BotanicalTheme.textHint)
                                    }
                                    Text(item.chineseName)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(item.isUnlocked ? BotanicalTheme.textPrimary : BotanicalTheme.textHint)
                                    Text(item.isUnlocked ? item.latinName : item.unlockCondition)
                                        .font(.system(size: 10, design: item.isUnlocked ? .serif : .default))
                                        .italic(item.isUnlocked)
                                        .foregroundColor(BotanicalTheme.textSecondary)
                                        .lineLimit(2)
                                }
                            }
                            .padding(11)
                            .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
                            .background(BotanicalTheme.surface.opacity(item.isUnlocked ? 1.0 : 0.56))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(item.isUnlocked ? Color(hex: item.tintHex).opacity(0.42) : BotanicalTheme.border, lineWidth: 1)
                            )
                            .rotation3DEffect(.degrees(isFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
                            .scaleEffect(x: isFlipped ? -1 : 1, y: 1)
                        }
                        .buttonStyle(.plain)
                        .disabled(!item.isUnlocked)
                    }
                }
            }
        }
        .padding(16)
    }
}

private struct FortuneDetailModalCard: View {
    let slip: MicroFortuneSlip
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("\(slip.season) · \(slip.rarity.badgeText)")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.warning)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(BotanicalTheme.gold.opacity(0.18))
                    .clipShape(Capsule())
                Spacer()
                Button("收起") { dismiss() }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primary)
            }

            Text(slip.signTitle)
                .font(.system(size: 21, weight: .heavy, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)

            if !slip.summary.isEmpty {
                Text(slip.summary)
                    .font(.system(size: 14))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(4)
            }

            VStack(alignment: .leading, spacing: 8) {
                Label("宜 · \(slip.yiText)", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primary)
                Label("忌 · \(slip.jiText)", systemImage: "minus.circle.fill")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.warning)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BotanicalTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 1))

            Spacer()
        }
        .padding(22)
        .background(BotanicalTheme.canvas.ignoresSafeArea())
    }
}
