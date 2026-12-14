import SwiftUI

/// 3D 微缩玻璃生态球成长树全屏视图 + Opal 级「森境 3D 藏品展柜」
/// - 1 步 = 1 叶（180 步圆满封存并解锁下一森境群落，完整保护老用户历史树木与四季签）
/// - 主舞台采用原生 SceneKit PBR 3D 玻璃生态球（360° 拖拽赏景、双指缩放、点击弹跳、昼夜实时光影）
/// - 彻底告别带白边 2D 贴图，左边缘 24pt 支持跟手右滑返回
struct GrowthTreeFullScreenView: View {
    var initialShowGallery: Bool = false

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var motionService = MotionTiltService.shared

    @State private var selectedTreeIndex: Int? = nil
    @State private var showGallery: Bool
    @State private var morningLightQuote: String? = nil
    @State private var buddyChatterText: String? = nil
    @State private var quoteIdx: Int = 0
    @State private var burstId: Int = 0
    @State private var terrariumPulse: Int = 0
    @State private var mascotChatterTask: Task<Void, Never>? = nil
    @State private var isMotionRetained: Bool = false

    init(initialShowGallery: Bool = false) {
        self.initialShowGallery = initialShowGallery
        self._showGallery = State(initialValue: initialShowGallery)
    }

    private static let morningLightQuotes: [String] = [
        "这一缕晨光已经落进玻璃生态球里，谢谢一直认真走路的自己。",
        "哪怕今天什么清单都没勾，停下来照顾此刻的呼吸也很算数。",
        "慢一点没关系，这方掌心森林一直稳稳地陪着你。"
    ]

    private static let birdChatterLines: [String] = [
        "啾，今天把难事拆小一寸，生态球里的嫩叶就多一寸光呢！",
        "转动生态球看看吧，每一阶礼物都是你真实走过的日子。",
        "拍拍翅膀给你打气，走累了就在森林里歇三分钟呀。"
    ]

    private static let todayTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    private static let recordDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "M月d日 HH:mm"
        return f
    }()

    private var isDark: Bool { true }
    private var hudPillBg: Color { Color(hex: 0x161D19).opacity(0.78) }
    private var hudPillBorder: Color { Color.white.opacity(0.11) }
    private var hudInkPrimary: Color { Color(hex: 0xF2F5F0) }
    private var hudInkSecondary: Color { Color(hex: 0xA8B5AD) }
    private var hudGold: Color { Color(hex: 0xE3C88D) }

    private var progress: ForestTreeProgressSummary {
        ForestTreeCatalog.computeProgress(
            totalShineCount: appState.totalShineSteps,
            activeTreeIndex: selectedTreeIndex,
            legacyUnlockedTreeFloor: appState.legacyUnlockedTreeFloor
        )
    }

    private var species: ForestSpeciesDescriptor {
        ForestTreeCatalog.species(forTreeIndex: progress.activeTreeIndex)
    }

    private var collectibleStates: [EcoCollectibleState] {
        EcoCollectibleCatalog.evaluate(
            shineRecords: appState.shineRecords,
            plans: appState.plans,
            habits: appState.habits,
            anchors: appState.anchors,
            collectedFortuneIds: appState.collectedFortuneIds
        )
    }

    private var unlockedCollectiblesCount: Int {
        collectibleStates.filter(\.isUnlocked).count
    }

    private var ecoMilestoneHint: String? {
        let thresholds = ForestTreeCatalog.ecoMilestoneThresholds
        let t1 = thresholds.count > 0 ? thresholds[0] : 18
        let t2 = thresholds.count > 1 ? thresholds[1] : 45
        let t3 = thresholds.count > 2 ? thresholds[2] : 80
        let t4 = thresholds.count > 3 ? thresholds[3] : 120
        let t5 = thresholds.count > 4 ? thresholds[4] : 155
        let c = progress.currentTreeStepCount
        if c >= ForestTreeCatalog.stepsPerTree {
            return "当前群落已达 \(ForestTreeCatalog.stepsPerTree) 步圆满封存"
        }
        if c == 0 { return "玻璃生态球里的种子永不枯萎，完成 1 小步就会发芽" }
        if c < t1 { return "再走 \(t1 - c) 步 · 球内长出\(species.eco1Label)" }
        if c < t2 { return "\(species.eco1Label)已入驻 · 再 \(t2 - c) 步点亮\(species.eco2Label)" }
        if c < t3 { return "\(species.eco2Label)已点亮 · 再 \(t3 - c) 步迎来\(species.eco3Label)" }
        if c < t4 { return "\(species.eco3Label)已陪伴 · 再 \(t4 - c) 步备好\(species.eco4Label)" }
        if c < t5 { return "\(species.eco4Label)在旁 · 再 \(t5 - c) 步点亮\(species.eco5Label)" }
        return "五阶 3D 生态已齐聚 · 再 \(ForestTreeCatalog.stepsPerTree - c) 步圆满封存"
    }

    var body: some View {
        ZStack {
            // 柔和晨雾 / 深森月夜立体背景
            ambientBackdrop

            // 居中微距光追全屏暗房生态球主舞台（无缝融底 #090B0A）
            VStack(spacing: 0) {
                Spacer(minLength: 62)

                ZStack {
                    Terrarium3DSceneView(
                        speciesIndex: progress.activeTreeIndex,
                        visibleLeafCount: progress.visibleLeafCount,
                        ecoUnlockedCount: progress.ecoUnlockedCount,
                        isDark: true,
                        pulseTrigger: terrariumPulse
                    ) {
                        terrariumPulse += 1
                        triggerBirdChatter()
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 360)

                    // 右下角小圆雀徽章（轻点打气）
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            Button {
                                SensoryFeedbackService.shared.lightTap()
                                terrariumPulse += 1
                                triggerBirdChatter()
                            } label: {
                                LivingCanopyBirdView(
                                    performance: .welcomeWave,
                                    size: 54,
                                    isStaticExport: false,
                                    enableTickleEgg: false,
                                    showGroundShadow: false
                                )
                                .padding(4)
                                .background(
                                    Circle()
                                        .fill(hudPillBg)
                                        .overlay(Circle().stroke(hudPillBorder, lineWidth: 1))
                                )
                            }
                            .buttonStyle(ScaleBounceButtonStyle(scale: 0.92))
                            .padding(.trailing, 20)
                        }
                    }
                    .frame(height: 340)
                }

                Text("单指轻推倾斜赏光 · 双指缩放 · 双击回正")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(hudInkSecondary.opacity(0.85))
                    .padding(.top, 2)

                exhibitionPlaqueSection
                    .padding(.horizontal, 22)
                    .padding(.top, 10)

                Spacer(minLength: 10)
            }

            // 纯植物莫兰迪花瓣绽放
            if burstId > 0 && !reduceMotion {
                BotanicalPetalDewBurstLayer(burstId: burstId, isGrand: false)
                    .ignoresSafeArea()
            }

            // 前景 HUD
            VStack(spacing: 0) {
                topHudSection
                    .padding(.top, 8)
                    .padding(.horizontal, 18)

                Spacer()

                bottomInteractionSection
                    .padding(.horizontal, 18)
                    .padding(.bottom, 16)
            }
        }
        .preferredColorScheme(.dark)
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
                totalShineCount: appState.totalShineSteps,
                activeTreeIndex: progress.activeTreeIndex,
                legacyUnlockedTreeFloor: appState.legacyUnlockedTreeFloor,
                onSelectTree: { pickedIdx in
                    selectedTreeIndex = pickedIdx
                    showGallery = false
                },
                onReplayRecord: { rec, stepIdx in
                    showGallery = false
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
                        appState.replayShineCelebration(record: rec, stepIndexInTree: stepIdx)
                    }
                }
            )
            .environmentObject(appState)
            .preferredColorScheme(.dark)
            .liquidGlassSheet(detents: [.large], cornerRadius: 34)
        }
    }

    private var ambientBackdrop: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: 0x090B0A), Color(hex: 0x090B0A), Color(hex: 0x060807)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [
                    Color(hex: species.glowHex).opacity(0.16),
                    Color(hex: 0x090B0A).opacity(0.0)
                ],
                center: UnitPoint(x: 0.5, y: 0.40),
                startRadius: 24,
                endRadius: 310
            )
            .ignoresSafeArea()
        }
    }

    // MARK: - 顶部 HUD（标准 3 段 HStack，彻底杜绝标题压盖）

    private var topHudSection: some View {
        let title = ForestTreeCatalog.speciesTitle(forTreeIndex: progress.activeTreeIndex)
        let subTitle = progress.totalTreesCount > 1
            ? "第 \(progress.activeTreeIndex + 1)/\(progress.totalTreesCount) 境 · \(title)"
            : "\(title) · \(progress.stageTitle)"

        return HStack(spacing: 10) {
            Button {
                SensoryFeedbackService.shared.lightTap()
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundColor(hudInkPrimary)
                    .frame(width: 38, height: 38)
                    .background(hudPillBg)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(hudPillBorder, lineWidth: 1))
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.92))
            .accessibilityLabel("关闭生态球")

            VStack(alignment: .leading, spacing: 1.5) {
                Text("掌心生态球")
                    .font(.system(size: 16.5, weight: .heavy, design: .rounded))
                    .foregroundColor(hudInkPrimary)
                    .lineLimit(1)
                Text(subTitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(hudInkSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            Button {
                SensoryFeedbackService.shared.selection()
                showGallery = true
            } label: {
                HStack(spacing: 4.5) {
                    Image(systemName: "cube.transparent.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text("展柜 \(unlockedCollectiblesCount)/18")
                        .font(.system(size: 11.5, weight: .bold))
                        .monospacedDigit()
                        .lineLimit(1)
                }
                .foregroundColor(hudInkPrimary)
                .padding(.horizontal, 11)
                .frame(height: 36)
                .background(hudPillBg)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(hudPillBorder, lineWidth: 1))
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.92))
            .accessibilityLabel("打开 3D 藏品展柜")
        }
    }

    // MARK: - 球体下方暗房展签（树种切换 + 叶子进度条 + 里程碑）

    private var exhibitionPlaqueSection: some View {
        let countText = "\(progress.currentTreeStepCount) / \(ForestTreeCatalog.stepsPerTree) 叶"
        let ratio = min(1.0, max(0.0, Double(progress.currentTreeStepCount) / Double(ForestTreeCatalog.stepsPerTree)))

        return VStack(spacing: 8) {
            HStack(spacing: 10) {
                if progress.totalTreesCount > 1 {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        selectedTreeIndex = max(0, progress.activeTreeIndex - 1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(progress.activeTreeIndex > 0 ? hudInkPrimary : hudInkSecondary.opacity(0.30))
                            .frame(width: 26, height: 26)
                    }
                    .disabled(progress.activeTreeIndex <= 0)
                }

                Text(ForestTreeCatalog.speciesTitle(forTreeIndex: progress.activeTreeIndex))
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundColor(hudInkPrimary)

                Spacer(minLength: 4)

                Text(countText)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(hudGold)

                if progress.totalTreesCount > 1 {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        selectedTreeIndex = min(progress.totalTreesCount - 1, progress.activeTreeIndex + 1)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(progress.activeTreeIndex < progress.totalTreesCount - 1 ? hudInkPrimary : hudInkSecondary.opacity(0.30))
                            .frame(width: 26, height: 26)
                    }
                    .disabled(progress.activeTreeIndex >= progress.totalTreesCount - 1)
                }
            }

            GeometryReader { barGeo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.10))
                    Capsule()
                        .fill(LinearGradient(colors: [hudGold.opacity(0.72), hudGold], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(4, barGeo.size.width * ratio))
                }
            }
            .frame(height: 5)

            if let hint = ecoMilestoneHint {
                Text(hint)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(hudInkSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(hudPillBg)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(hudPillBorder, lineWidth: 1)
        )
    }

    // MARK: - 底部交互区

    private var bottomInteractionSection: some View {
        VStack(spacing: 10) {
            if let chatter = buddyChatterText {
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
                    label: creditedToday ? "按住再送一束暖光" : "按住送一缕晨光 (+1 步)",
                    chargingLabel: "晨光正在落进生态球...",
                    completedLabel: creditedToday ? "已经感受到温柔了" : "生态球又亮了一点",
                    resetAfterCompletion: true,
                    onCharged: {
                        sendMorningLight()
                    }
                )
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func triggerBirdChatter() {
        mascotChatterTask?.cancel()
        let line = Self.birdChatterLines[quoteIdx % Self.birdChatterLines.count]
        quoteIdx += 1
        withAnimation(BotanicalMotion.gentleFade) {
            buddyChatterText = line
        }
        mascotChatterTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_600_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(BotanicalMotion.gentleFade) {
                buddyChatterText = nil
            }
        }
    }

    private func sendMorningLight() {
        buddyChatterText = nil
        let alreadyCredited = appState.hasCreditedMorningLightToday
        let quote = alreadyCredited
            ? "今天的首缕晨光已记入生态球，此刻继续抱抱还在路上的自己。"
            : Self.morningLightQuotes[quoteIdx % Self.morningLightQuotes.count]
        quoteIdx += 1
        withAnimation(BotanicalMotion.gentleFade) {
            morningLightQuote = quote
        }
        burstId += 1
        terrariumPulse += 1
        SensoryFeedbackService.shared.celebrateGrand(soundEnabled: appState.soundEnabled, soundPack: appState.soundPack)

        Task { @MainActor in
            _ = await appState.celebrateFreely(
                title: "送给生态球的一缕晨光",
                sourceKind: .growthMorningLight,
                emitSensory: false
            )
        }
    }
}

// MARK: - Opal 级「森境 3D 藏品展柜」4 分段图鉴

private enum FieldJournalSegment: Int, CaseIterable, Identifiable {
    case artifacts3D = 0
    case biomes = 1
    case fortunes = 2
    case memories = 3

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .artifacts3D: return "3D 展柜"
        case .biomes: return "森境群落"
        case .fortunes: return "四季签"
        case .memories: return "叶片回忆"
        }
    }
}

/// 4 分段「森境 3D 藏品展柜」（保留 `ui_snapshot_ready_gallery`，零白边高定展台）
private struct ForestGallerySheet: View {
    let totalShineCount: Int
    let activeTreeIndex: Int
    let legacyUnlockedTreeFloor: Int
    let onSelectTree: (Int) -> Void
    let onReplayRecord: (ShineRecord, Int) -> Void

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var segment: FieldJournalSegment = .artifacts3D
    @State private var rarityFilter: EcoCollectibleRarity? = nil
    @State private var inspectingCollectible: EcoCollectibleState? = nil
    @State private var selectedFortune: MicroFortuneSlip? = nil

    private var isDark: Bool { colorScheme == .dark }

    private var progress: ForestTreeProgressSummary {
        ForestTreeCatalog.computeProgress(
            totalShineCount: totalShineCount,
            activeTreeIndex: activeTreeIndex,
            legacyUnlockedTreeFloor: legacyUnlockedTreeFloor
        )
    }

    private var collectibleStates: [EcoCollectibleState] {
        EcoCollectibleCatalog.evaluate(
            shineRecords: appState.shineRecords,
            plans: appState.plans,
            habits: appState.habits,
            anchors: appState.anchors,
            collectedFortuneIds: appState.collectedFortuneIds
        )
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

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                segmentBar
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)

                ScrollView {
                    switch segment {
                    case .artifacts3D:
                        artifacts3DSection
                    case .biomes:
                        biomesSection
                    case .fortunes:
                        fortunesSection
                    case .memories:
                        memoriesSection
                    }
                }
            }
            .background(BotanicalTheme.canvas.ignoresSafeArea())
            .navigationTitle("森境 3D 博物展柜")
            .preferredColorScheme(.dark)
        .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ui_snapshot_ready_gallery")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundColor(BotanicalTheme.primary)
                }
            }
            .sheet(item: $inspectingCollectible) { state in
                Collectible3DInspectModal(state: state)
                    .preferredColorScheme(.dark)
                    .presentationDetents([.large])
            }
            .sheet(item: $selectedFortune) { slip in
                FortuneDetailModalCard(slip: slip)
                    .preferredColorScheme(.dark)
                    .presentationDetents([.medium])
            }
        }
    }

    private var segmentBar: some View {
        HStack(spacing: 6) {
            ForEach(FieldJournalSegment.allCases) { item in
                let selected = segment == item
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        segment = item
                    }
                } label: {
                    Text(item.title)
                        .font(.system(size: 12.5, weight: selected ? .bold : .medium))
                        .foregroundColor(selected ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 32)
                        .background(selected ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule().stroke(selected ? Color.clear : BotanicalTheme.border, lineWidth: 0.7)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 1. Opal 级 18 件 3D 藏品展柜

    private var artifacts3DSection: some View {
        let all = collectibleStates
        let unlockedCount = all.filter(\.isUnlocked).count
        let filtered = rarityFilter == nil ? all : all.filter { $0.spec.rarity == rarityFilter }

        return VStack(alignment: .leading, spacing: 14) {
            // 顶部总览进度卡
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("已点亮 \(unlockedCount) / \(all.count) 件立体信物")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text("从常青微光到流光秘藏，每一件都可以点开 360° 手指盘玩")
                        .font(.system(size: 12))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
                Spacer()
                Text("\(Int(Double(unlockedCount) / Double(max(1, all.count)) * 100))%")
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .padding(14)
            .background(BotanicalTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 0.9))

            // 4 档稀缺度筛选胶囊
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    rarityPill(title: "全部 18", isSelected: rarityFilter == nil, accent: BotanicalTheme.primary) {
                        rarityFilter = nil
                    }
                    ForEach(EcoCollectibleRarity.allCases) { r in
                        let cnt = all.filter { $0.spec.rarity == r && $0.isUnlocked }.count
                        let tot = all.filter { $0.spec.rarity == r }.count
                        rarityPill(
                            title: "\(r.badgeText) \(cnt)/\(tot)",
                            isSelected: rarityFilter == r,
                            accent: Color(hex: r.accentHex)
                        ) {
                            rarityFilter = r
                        }
                    }
                }
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(filtered) { item in
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        inspectingCollectible = item
                    } label: {
                        collectible3DCard(item)
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                }
            }
        }
        .padding(16)
    }

    private func rarityPill(title: String, isSelected: Bool, accent: Color, action: @escaping () -> Void) -> some View {
        Button {
            SensoryFeedbackService.shared.selection()
            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                action()
            }
        } label: {
            Text(title)
                .font(.system(size: 11.5, weight: isSelected ? .bold : .medium))
                .foregroundColor(isSelected ? .white : BotanicalTheme.textSecondary)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(isSelected ? accent : BotanicalTheme.surfaceMuted)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(isSelected ? Color.clear : BotanicalTheme.border, lineWidth: 0.7))
        }
        .buttonStyle(.plain)
    }

    private func collectible3DCard(_ state: EcoCollectibleState) -> some View {
        let rarityColor = Color(hex: state.spec.rarity.accentHex)
        return VStack(alignment: .leading, spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        RadialGradient(
                            colors: state.isUnlocked
                                ? [rarityColor.opacity(isDark ? 0.28 : 0.16), BotanicalTheme.surfaceMuted.opacity(0.65)]
                                : [BotanicalTheme.surfaceMuted.opacity(0.85), BotanicalTheme.surfaceMuted.opacity(0.55)],
                            center: .center,
                            startRadius: 6,
                            endRadius: 90
                        )
                    )
                    .frame(height: 118)

                Collectible3DThumbnailView(spec: state.spec, isUnlocked: state.isUnlocked)
                    .frame(width: 96, height: 96)
                    .opacity(state.isUnlocked ? 1.0 : 0.45)

                VStack {
                    HStack {
                        Text(state.spec.rarity.badgeText)
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(state.isUnlocked ? rarityColor : BotanicalTheme.textHint)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(BotanicalTheme.surface.opacity(0.86))
                            .clipShape(Capsule())
                        Spacer()
                        Image(systemName: state.isUnlocked ? "cube.fill" : "lock.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(state.isUnlocked ? rarityColor : BotanicalTheme.textHint)
                    }
                    Spacer()
                }
                .padding(8)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(state.spec.name)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(state.isUnlocked ? BotanicalTheme.textPrimary : BotanicalTheme.textSecondary)
                    .lineLimit(1)

                Text(state.isUnlocked ? (state.inscribedStepText ?? state.progressText) : state.progressText)
                    .font(.system(size: 11))
                    .foregroundColor(state.isUnlocked ? rarityColor : BotanicalTheme.textHint)
                    .lineLimit(1)
            }
            .padding(.horizontal, 4)
        }
        .padding(9)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(state.isUnlocked ? rarityColor.opacity(0.38) : BotanicalTheme.border, lineWidth: 1)
        )
    }

    // MARK: - 2. 6 大森境群落（干净纯净无白边卡片）

    private var biomesSection: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach(0..<max(6, progress.totalTreesCount), id: \.self) { idx in
                let sp = ForestTreeCatalog.species(forTreeIndex: idx)
                let unlocked = idx < progress.totalTreesCount
                let stepsInThis = unlocked ? min(ForestTreeCatalog.stepsPerTree, max(0, totalShineCount - idx * ForestTreeCatalog.stepsPerTree)) : 0
                let isSelected = idx == activeTreeIndex
                let isCompleted = stepsInThis >= ForestTreeCatalog.stepsPerTree

                Button {
                    guard unlocked else { return }
                    SensoryFeedbackService.shared.lightTap()
                    onSelectTree(idx)
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        ZStack(alignment: .topTrailing) {
                            Color.clear
                                .frame(height: 118)
                                .overlay {
                                    Image(isDark ? sp.bgDarkAsset : sp.bgLightAsset)
                                        .resizable()
                                        .scaledToFill()
                                        .allowsHitTesting(false)
                                }
                                .clipped()
                                .opacity(unlocked ? 1.0 : 0.42)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                            if !unlocked {
                                Image(systemName: "lock.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(6)
                                    .background(Color.black.opacity(0.45))
                                    .clipShape(Circle())
                                    .padding(8)
                            } else if isCompleted {
                                Text("已圆满")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundColor(Color(hex: 0x6B4411))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(Color(hex: 0xFBE39E))
                                    .clipShape(Capsule())
                                    .padding(8)
                            } else if isSelected {
                                Text("当前展示")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(BotanicalTheme.primary)
                                    .clipShape(Capsule())
                                    .padding(8)
                            }
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(ForestTreeCatalog.speciesTitle(forTreeIndex: idx))
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundColor(BotanicalTheme.textPrimary)
                                .lineLimit(1)
                            Text(unlocked ? "已生长 \(stepsInThis)/\(ForestTreeCatalog.stepsPerTree) 叶" : "第 \(idx * ForestTreeCatalog.stepsPerTree + 1) 步解锁")
                                .font(.system(size: 11))
                                .foregroundColor(BotanicalTheme.textSecondary)
                        }
                        .padding(.horizontal, 4)
                    }
                    .padding(9)
                    .background(BotanicalTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(isSelected ? BotanicalTheme.primary : BotanicalTheme.border, lineWidth: isSelected ? 1.6 : 0.9)
                    )
                }
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .buttonStyle(.plain)
                .disabled(!unlocked)
            }
        }
        .padding(16)
    }

    // MARK: - 3. 四季松弛签

    private var fortunesSection: some View {
        let unlockedIds = appState.collectedFortuneIds
        return VStack(alignment: .leading, spacing: 12) {
            Text("每次在庆祝海报翻到或抽中四季松弛签，都会真实收藏进这里（已集 \(unlockedIds.count)/\(CelebrationLibrary.fortuneSlips.count)）。")
                .font(.system(size: 12))
                .foregroundColor(BotanicalTheme.textSecondary)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(CelebrationLibrary.fortuneSlips) { slip in
                    let has = unlockedIds.contains(slip.id)
                    Button {
                        guard has else { return }
                        SensoryFeedbackService.shared.lightTap()
                        selectedFortune = slip
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(slip.season)
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundColor(has ? BotanicalTheme.warning : BotanicalTheme.textHint)
                                Spacer()
                                Image(systemName: has ? "seal.fill" : "lock")
                                    .font(.system(size: 11))
                                    .foregroundColor(has ? BotanicalTheme.gold : BotanicalTheme.textHint)
                            }
                            Text(has ? slip.signTitle : "未解锁四季签")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(has ? BotanicalTheme.textPrimary : BotanicalTheme.textHint)
                            Text(has ? "宜：\(slip.yiText)" : "抽签遇此签时自动收存")
                                .font(.system(size: 11))
                                .foregroundColor(BotanicalTheme.textSecondary)
                                .lineLimit(2)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
                        .background(BotanicalTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(has ? BotanicalTheme.gold.opacity(0.45) : BotanicalTheme.border, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(!has)
                }
            }
        }
        .padding(16)
    }

    // MARK: - 4. 叶片回忆时间轴（点按可重温当时庆祝海报）

    private var memoriesSection: some View {
        let recent = Array(appState.shineRecords.prefix(30))
        let weightedEntries: [(record: ShineRecord, stepNum: Int)] = {
            var cursor = max(1, appState.totalShineSteps)
            return recent.map { rec in
                let step = max(1, cursor)
                cursor -= rec.effectiveWeight
                return (rec, step)
            }
        }()
        return LazyVStack(alignment: .leading, spacing: 10) {
            Text("点按任意一步微光记录，随时重温当时的庆祝留念卡片。")
                .font(.system(size: 12))
                .foregroundColor(BotanicalTheme.textSecondary)

            if weightedEntries.isEmpty {
                Text("还没有发光记录，完成第一个微小一步后会立刻收存到这里。")
                    .font(.system(size: 13))
                    .foregroundColor(BotanicalTheme.textHint)
                    .padding(.vertical, 24)
            } else {
                ForEach(weightedEntries, id: \.record.id) { entry in
                    let rec = entry.record
                    let stepNum = entry.stepNum
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        onReplayRecord(rec, ((stepNum - 1) % ForestTreeCatalog.stepsPerTree) + 1)
                    } label: {
                        HStack(spacing: 12) {
                            Text("#\(stepNum)")
                                .font(.system(size: 12, weight: .heavy, design: .rounded))
                                .monospacedDigit()
                                .foregroundColor(BotanicalTheme.primaryDark)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(BotanicalTheme.primarySoft)
                                .clipShape(Capsule())

                            VStack(alignment: .leading, spacing: 2) {
                                Text(rec.title)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .lineLimit(1)
                                Text(formatTime(rec.timestamp))
                                    .font(.system(size: 11))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                            }
                            Spacer()
                            Text("重温")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(BotanicalTheme.primary)
                        }
                        .padding(12)
                        .background(BotanicalTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .stroke(BotanicalTheme.border, lineWidth: 0.8)
                        )
                    }
                    .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
    }

    private func formatTime(_ ms: Int64) -> String {
        BotanicalTheme.monthDayTimeFormatter.string(from: Date(timeIntervalSince1970: Double(ms) / 1000.0))
    }
}

/// 单件 3D 藏品 360° 手指盘玩详情卡
private struct Collectible3DInspectModal: View {
    let state: EcoCollectibleState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }
    private var rarityColor: Color { Color(hex: state.spec.rarity.accentHex) }

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("\(state.spec.rarity.badgeText) · No.\(String(format: "%02d", state.spec.order))")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(rarityColor)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(rarityColor.opacity(0.15))
                    .clipShape(Capsule())
                Spacer()
                Button("收起") { dismiss() }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primary)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)

            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(
                        RadialGradient(
                            colors: state.isUnlocked
                                ? [rarityColor.opacity(isDark ? 0.30 : 0.16), BotanicalTheme.surfaceMuted]
                                : [BotanicalTheme.surfaceMuted, BotanicalTheme.surface],
                            center: .center,
                            startRadius: 15,
                            endRadius: 180
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .stroke(rarityColor.opacity(0.32), lineWidth: 1)
                    )

                InteractiveCollectible3DStage(
                    spec: state.spec,
                    isUnlocked: state.isUnlocked,
                    isDark: isDark
                )
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))

                VStack {
                    Spacer()
                    Text("单指拖拽可 360° 盘玩这件 3D 信物")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(BotanicalTheme.textHint)
                        .padding(.bottom, 12)
                }
                .allowsHitTesting(false)
            }
            .frame(height: 290)
            .padding(.horizontal, 20)

            VStack(alignment: .leading, spacing: 10) {
                Text(state.spec.name)
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundColor(BotanicalTheme.textPrimary)

                Text(state.spec.subtitle)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textHint)

                Text(state.spec.story)
                    .font(.system(size: 14))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(4)

                Divider().overlay(BotanicalTheme.divider)

                HStack(spacing: 8) {
                    Image(systemName: state.isUnlocked ? "checkmark.seal.fill" : "clock")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(state.isUnlocked ? rarityColor : BotanicalTheme.textHint)
                    Text(state.isUnlocked
                         ? (state.inscribedStepText ?? "已收藏进你的森境展柜")
                         : "解锁契机：\(state.spec.unlockRule)（\(state.progressText)）")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(state.isUnlocked ? rarityColor : BotanicalTheme.textSecondary)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BotanicalTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 1))
            .padding(.horizontal, 20)

            Spacer()
        }
        .background(BotanicalTheme.canvas.ignoresSafeArea())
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
