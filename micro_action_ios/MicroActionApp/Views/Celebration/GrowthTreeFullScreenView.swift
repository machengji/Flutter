import SwiftUI

/// 《微步风物帖》—— 全站统一棉纸压花画册 × 暗房拾遗贴画（方案 A）
/// - 视觉控密度：按自然月摊开，以「1 日 1 枝/叶」Canvas 批绘（单页封顶 ≤ 31 枚）
/// - 导航控视野：默认只看当月，顶部支持年度 12 格微缩月画目录与拾遗夹速览
/// - 轻盈零负罪：彻底告别暗房强制锁死、灰锁网格与手游稀缺度，点叶重温当日全部记录
struct GrowthTreeFullScreenView: View {
    var initialShowGallery: Bool = false

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var displayedYear: Int
    @State private var displayedMonth: Int
    @State private var selectedDayBucket: ShineDayBucket? = nil
    @State private var showYearDirectory: Bool = false
    @State private var showCollectionDrawer: Bool
    @State private var inspectedCollectible: EcoCollectibleState? = nil
    @State private var morningLightQuote: String? = nil
    @State private var buddyChatterText: String? = nil
    @State private var quoteIdx: Int = 0
    @State private var mascotChatterTask: Task<Void, Never>? = nil

    init(initialShowGallery: Bool = false) {
        self.initialShowGallery = initialShowGallery
        self._showCollectionDrawer = State(initialValue: initialShowGallery)
        let now = Date()
        let comps = Calendar.current.dateComponents([.year, .month], from: now)
        self._displayedYear = State(initialValue: comps.year ?? 2026)
        self._displayedMonth = State(initialValue: comps.month ?? 1)
    }

    private static let morningLightQuotes: [String] = [
        "这一缕晨光已经落进风物帖的棉纸里，谢谢一直认真走路的自己。",
        "哪怕今天什么清单都没勾，停下来照顾此刻的呼吸也很算数。",
        "慢一点没关系，这本手帐会一页一页替你收好每一个细微片刻。"
    ]

    private static let birdChatterLines: [String] = [
        "啾，这一页只管安安静静收着走过的日子，多一叶少一叶都很好看。",
        "轻点画纸上的小叶片，随时都能翻出那天做过的小事呀。",
        "走累了就先把事情放进冬眠匣，歇够了回来我还会给你衔拾遗片。"
    ]

    private var isDark: Bool { colorScheme == .dark }
    private var canvasBg: Color { isDark ? Color(hex: 0x121915) : Color(hex: 0xF7F4EC) }
    private var inkPrimary: Color { isDark ? Color(hex: 0xF1F4EE) : Color(hex: 0x243028) }
    private var inkSecondary: Color { isDark ? Color(hex: 0x9EACA2) : Color(hex: 0x677268) }
    private var pillBg: Color { isDark ? Color(hex: 0x1D2822) : Color(hex: 0xEFEAE0) }

    private var currentMonthBucket: ShineMonthBucket? {
        appState.shineMonthIndex.bucket(year: displayedYear, month: displayedMonth)
    }

    private var displayMonthDescriptor: ShineMonthBucket {
        currentMonthBucket ?? ShineMonthBucket(
            id: ShineMonthIndex.monthKey(year: displayedYear, month: displayedMonth),
            year: displayedYear,
            month: displayedMonth,
            days: [],
            recordCount: 0,
            totalWeightedSteps: 0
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

    private var unlockedCollectibles: [EcoCollectibleState] {
        collectibleStates.filter(\.isUnlocked)
    }

    private var nextHintCollectible: EcoCollectibleState? {
        collectibleStates.first(where: { !$0.isUnlocked })
    }

    /// 严格筛选真实解锁时间戳落入当前浏览年月的贴画；若无，则温柔呈现最近 1 件伴读贴画
    private var monthFeaturedCollectibles: (items: [EcoCollectibleState], isCurrentMonthMatched: Bool) {
        let cal = Calendar.current
        let matched = unlockedCollectibles.filter { state in
            guard let ts = state.unlockedTimestampMs else { return false }
            let d = Date(timeIntervalSince1970: TimeInterval(ts) / 1000.0)
            let c = cal.dateComponents([.year, .month], from: d)
            return c.year == displayedYear && c.month == displayedMonth
        }
        if !matched.isEmpty {
            return (matched, true)
        }
        if let latest = unlockedCollectibles.last {
            return ([latest], false)
        }
        return ([], false)
    }

    private var collectedFortunes: [MicroFortuneSlip] {
        CelebrationLibrary.fortuneSlips.filter { appState.collectedFortuneIds.contains($0.id) }
    }

    private var treeProgress: ForestTreeProgressSummary {
        ForestTreeCatalog.computeProgress(
            totalShineCount: appState.totalShineSteps,
            activeTreeIndex: nil,
            legacyUnlockedTreeFloor: appState.legacyUnlockedTreeFloor
        )
    }

    var body: some View {
        ZStack {
            canvasBg.ignoresSafeArea()

            VStack(spacing: 0) {
                topNavHeader
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        monthEditorialHeader

                        FolioMonthCanvasView(
                            bucket: currentMonthBucket,
                            year: displayedYear,
                            month: displayedMonth,
                            selectedDayId: selectedDayBucket?.id,
                            isDark: isDark
                        ) { tappedDay in
                            selectedDayBucket = tappedDay
                        }
                        .frame(height: 332)

                        if currentMonthBucket == nil {
                            emptyMonthNoteCard
                        } else {
                            monthCaptionTipRow
                        }

                        if let chatter = buddyChatterText ?? morningLightQuote {
                            softSpeechCard(chatter)
                        }

                        let featured = monthFeaturedCollectibles
                        if !featured.items.isEmpty {
                            monthStickersSection(
                                items: featured.items,
                                isMonthMatched: featured.isCurrentMonthMatched
                            )
                        }

                        bottomActionSection
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 28)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ui_snapshot_ready_growth_tree")
        .simultaneousGesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    if value.startLocation.x < 28 && value.translation.width > 72 && abs(value.translation.height) < 60 {
                        SensoryFeedbackService.shared.lightTap()
                        dismiss()
                    }
                }
        )
        .onDisappear {
            mascotChatterTask?.cancel()
            mascotChatterTask = nil
        }
        #if DEBUG
        .onChange(of: appState.snapshotRenderEpoch) { _ in
            guard UISnapshotLaunchConfig.isEnabled else { return }
            let wantGallery = (UISnapshotLaunchConfig.scene == .forestGallery)
            if showCollectionDrawer != wantGallery {
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) {
                    showCollectionDrawer = wantGallery
                }
            }
        }
        #endif
        .sheet(item: $selectedDayBucket) { dayBucket in
            FolioDayDetailSheet(
                dayBucket: dayBucket,
                isDark: isDark,
                onReplay: { record, dayIndex in
                    selectedDayBucket = nil
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
                        appState.replayShineCelebration(record: record, stepIndexInTree: dayIndex)
                    }
                }
            )
            .liquidGlassSheet(detents: [.medium, .large], cornerRadius: 30)
        }
        .sheet(isPresented: $showYearDirectory) {
            FolioYearDirectorySheet(
                initialYear: displayedYear,
                selectedMonth: displayedMonth,
                index: appState.shineMonthIndex,
                isDark: isDark
            ) { pickedYear, pickedMonth in
                withAnimation(BotanicalMotion.fluidSwitch) {
                    displayedYear = pickedYear
                    displayedMonth = pickedMonth
                    selectedDayBucket = nil
                }
                showYearDirectory = false
            }
            .liquidGlassSheet(detents: [.large], cornerRadius: 32)
        }
        .sheet(isPresented: $showCollectionDrawer) {
            FolioCollectionDrawerSheet(
                unlockedCollectibles: unlockedCollectibles,
                nextHintCollectible: nextHintCollectible,
                unlockedTreeCount: treeProgress.totalTreesCount,
                activeTreeIndex: treeProgress.activeTreeIndex,
                activeTreeSteps: treeProgress.currentTreeStepCount,
                activeEcoCount: treeProgress.ecoUnlockedCount,
                activeLeafCount: treeProgress.visibleLeafCount,
                fortunes: collectedFortunes,
                isDark: isDark
            )
            .liquidGlassSheet(detents: [.large], cornerRadius: 34)
        }
        .sheet(item: $inspectedCollectible) { item in
            CollectiblePhotoInspectSheet(state: item)
                .preferredColorScheme(.dark)
                .liquidGlassSheet(detents: [.large], cornerRadius: 32)
        }
    }

    // MARK: - 顶部极简 1 行导航栏

    private var topNavHeader: some View {
        HStack(spacing: 8) {
            Button {
                SensoryFeedbackService.shared.lightTap()
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(inkPrimary)
                    .frame(width: 36, height: 36)
                    .background(pillBg)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 4)

            HStack(spacing: 4) {
                Button {
                    SensoryFeedbackService.shared.selection()
                    stepMonth(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(inkSecondary)
                        .frame(width: 28, height: 32)
                }
                .buttonStyle(.plain)

                Button {
                    SensoryFeedbackService.shared.selection()
                    showYearDirectory = true
                } label: {
                    HStack(spacing: 4) {
                        Text("\(String(displayedYear)) · \(displayedMonth)月")
                            .font(.system(size: 14.5, weight: .bold, design: .rounded))
                            .foregroundColor(inkPrimary)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(inkSecondary)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.plain)

                Button {
                    SensoryFeedbackService.shared.selection()
                    stepMonth(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(canStepForward ? inkSecondary : inkSecondary.opacity(0.32))
                        .frame(width: 28, height: 32)
                }
                .buttonStyle(.plain)
                .disabled(!canStepForward)
            }
            .padding(.horizontal, 4)
            .background(pillBg)
            .clipShape(Capsule())

            Spacer(minLength: 4)

            Button {
                SensoryFeedbackService.shared.selection()
                showCollectionDrawer = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "bookmark.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primary)
                    Text("拾遗夹 \(unlockedCollectibles.count)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(inkPrimary)
                        .monospacedDigit()
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(pillBg)
                .clipShape(Capsule())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
        }
    }

    // MARK: - 当月手帐题头与小圆雀

    private var monthEditorialHeader: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("微步风物帖 · \(displayMonthDescriptor.seasonalLeafLabel)")
                    .font(.system(size: 19, weight: .heavy, design: .rounded))
                    .foregroundColor(inkPrimary)

                let activeDays = currentMonthBucket?.activeDayCount ?? 0
                let steps = currentMonthBucket?.totalWeightedSteps ?? 0
                Text(
                    activeDays > 0
                        ? "本月轻盈同行 \(activeDays) 天 · 共 \(steps) 步"
                        : "这一页棉纸安静留白，随时迈出第一小步"
                )
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(inkSecondary)
            }

            Spacer(minLength: 6)

            Button {
                SensoryFeedbackService.shared.lightTap()
                triggerBirdChatter()
            } label: {
                LivingCanopyBirdView(
                    performance: buddyChatterText != nil ? .welcomeWave : .idleCompanion,
                    size: 52,
                    isStaticExport: false,
                    enableTickleEgg: false,
                    showGroundShadow: false
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("轻点小圆雀听一句悄悄话")
        }
    }

    private var emptyMonthNoteCard: some View {
        HStack(spacing: 8) {
            Image(systemName: "leaf")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(BotanicalTheme.primary)
            Text("纸页上没有打卡考勤框——走了 3 步是疏朗的画，走了 30 步也是繁茂的画。")
                .font(.system(size: 12))
                .foregroundColor(inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(pillBg.opacity(0.65))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var monthCaptionTipRow: some View {
        HStack(spacing: 6) {
            Image(systemName: "hand.tap")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(BotanicalTheme.primary)
            Text("轻触棉纸上任意叶片，翻开那一天的全部微步记录 · 1 日 1 枝不拥挤")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(inkSecondary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4)
    }

    private func softSpeechCard(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12.5, weight: .medium))
            .foregroundColor(inkPrimary)
            .lineSpacing(3)
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(pillBg)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .transition(.opacity)
    }

    // MARK: - 窄米白相纸边暗房拾遗贴画（100% 化解黑底 JPG 冲突）

    private func monthStickersSection(items: [EcoCollectibleState], isMonthMatched: Bool) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(isMonthMatched ? "本月拾遗贴画" : "案头伴读贴画")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(inkPrimary)
                Spacer()
                Button("查看全部") {
                    SensoryFeedbackService.shared.selection()
                    showCollectionDrawer = true
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(BotanicalTheme.primary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(items) { item in
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            inspectedCollectible = item
                        } label: {
                            MuseumPhotoStickerCard(state: item, isDark: isDark)
                                .frame(width: 158)
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    // MARK: - 底部送晨光与折角签

    private var bottomActionSection: some View {
        VStack(spacing: 10) {
            let creditedToday = appState.hasCreditedMorningLightToday
            ChargeToShineButton(
                label: creditedToday ? "按住再送一束暖光" : "按住送一缕晨光 (+1 步)",
                chargingLabel: "晨光正在落进风物帖...",
                completedLabel: creditedToday ? "已经感受到温柔了" : "纸上落下一片新叶",
                resetAfterCompletion: true,
                onCharged: {
                    sendMorningLight()
                }
            )
            .frame(maxWidth: .infinity)

            if !collectedFortunes.isEmpty {
                Button {
                    SensoryFeedbackService.shared.selection()
                    showCollectionDrawer = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "bookmark")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text("已夹入 \(collectedFortunes.count) 张四季松弛签书签 · 轻点翻看")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundColor(inkSecondary)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 4)
    }

    // MARK: - 翻月逻辑

    private var canStepForward: Bool {
        let nowComps = Calendar.current.dateComponents([.year, .month], from: Date())
        let nowY = nowComps.year ?? 2026
        let nowM = nowComps.month ?? 1
        return displayedYear < nowY || (displayedYear == nowY && displayedMonth < nowM)
    }

    private func stepMonth(by delta: Int) {
        var y = displayedYear
        var m = displayedMonth + delta
        if m < 1 {
            y -= 1
            m = 12
        } else if m > 12 {
            y += 1
            m = 1
        }
        let nowComps = Calendar.current.dateComponents([.year, .month], from: Date())
        let nowY = nowComps.year ?? 2026
        let nowM = nowComps.month ?? 1
        if y > nowY || (y == nowY && m > nowM) {
            return
        }
        withAnimation(BotanicalMotion.fluidSwitch) {
            displayedYear = y
            displayedMonth = m
            selectedDayBucket = nil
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
            ? "今天的首缕晨光已压进本月风物帖，此刻继续抱抱还在路上的自己。"
            : Self.morningLightQuotes[quoteIdx % Self.morningLightQuotes.count]
        quoteIdx += 1
        withAnimation(BotanicalMotion.gentleFade) {
            morningLightQuote = quote
        }
        SensoryFeedbackService.shared.celebrateGrand(soundEnabled: appState.soundEnabled, soundPack: appState.soundPack)

        Task { @MainActor in
            _ = await appState.celebrateFreely(
                title: "送给风物帖的一缕晨光",
                sourceKind: .growthMorningLight,
                emitSensory: false
            )
        }
    }
}

// MARK: - 窄米白相纸边暗房贴画卡片

private struct MuseumPhotoStickerCard: View {
    let state: EcoCollectibleState
    let isDark: Bool

    var body: some View {
        let frameColor = isDark ? Color(hex: 0x26312B) : Color(hex: 0xFFFDF8)
        let borderColor = isDark ? Color.white.opacity(0.12) : Color(hex: 0xDED6C7)
        let titleColor = isDark ? Color(hex: 0xF0F3ED) : Color(hex: 0x27332B)
        let noteColor = isDark ? Color(hex: 0x9EACA2) : Color(hex: 0x6D756D)

        VStack(alignment: .leading, spacing: 7) {
            ZStack {
                Image(String(format: "CollectibleMovie%02d", min(max(state.spec.order, 1), 18)))
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(height: 110)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .padding(4)
            .background(frameColor)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(borderColor, lineWidth: 0.9)
            )
            .shadow(color: Color.black.opacity(isDark ? 0.24 : 0.08), radius: 5, y: 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(state.spec.name)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(titleColor)
                    .lineLimit(1)
                Text(state.inscribedStepText ?? "已收入你的森境画册")
                    .font(.system(size: 10.5))
                    .foregroundColor(noteColor)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(9)
        .background(isDark ? Color(hex: 0x1A241E) : Color(hex: 0xFBF8F1))
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(borderColor.opacity(0.8), lineWidth: 0.8)
        )
    }
}

// MARK: - 点击叶片弹出的「当日微步小笺」Sheet

private struct FolioDayDetailSheet: View {
    let dayBucket: ShineDayBucket
    let isDark: Bool
    let onReplay: (ShineRecord, Int) -> Void

    @Environment(\.dismiss) private var dismiss

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Text("\(dayBucket.year)年\(dayBucket.month)月\(dayBucket.day)日")
                            .font(.system(size: 18, weight: .heavy, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Spacer()
                        Text("\(dayBucket.records.count) 件 · +\(dayBucket.totalWeight) 步")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }

                    ForEach(Array(dayBucket.records.enumerated()), id: \.element.id) { idx, rec in
                        let tStr = Self.timeFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(rec.timestamp) / 1000.0))
                        HStack(spacing: 12) {
                            Image(systemName: rec.isGrand ? "seal.fill" : "leaf.fill")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(rec.isGrand ? BotanicalTheme.warning : BotanicalTheme.primary)
                                .frame(width: 30, height: 30)
                                .background(BotanicalTheme.primarySoft.opacity(0.65))
                                .clipShape(Circle())

                            VStack(alignment: .leading, spacing: 2) {
                                Text(rec.title)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                Text("\(tStr) · +\(rec.effectiveWeight) 步")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                            }

                            Spacer()

                            Button {
                                SensoryFeedbackService.shared.lightTap()
                                onReplay(rec, dayBucket.records.count - idx)
                            } label: {
                                Text("重温")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(BotanicalTheme.primaryDark)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .background(BotanicalTheme.primarySoft)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(12)
                        .background(BotanicalTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .stroke(BotanicalTheme.border, lineWidth: 0.8)
                        )
                    }
                }
                .padding(18)
            }
            .background((isDark ? Color(hex: 0x121915) : Color(hex: 0xF7F4EC)).ignoresSafeArea())
            .navigationTitle("当日微步小笺")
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

// MARK: - 年度 12 格微缩月画目录 Sheet

private struct FolioYearDirectorySheet: View {
    let initialYear: Int
    let selectedMonth: Int
    let index: ShineMonthIndex
    let isDark: Bool
    let onSelectMonth: (Int, Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var browsingYear: Int

    init(
        initialYear: Int,
        selectedMonth: Int,
        index: ShineMonthIndex,
        isDark: Bool,
        onSelectMonth: @escaping (Int, Int) -> Void
    ) {
        self.initialYear = initialYear
        self.selectedMonth = selectedMonth
        self.index = index
        self.isDark = isDark
        self.onSelectMonth = onSelectMonth
        self._browsingYear = State(initialValue: initialYear)
    }

    private var yearsList: [Int] {
        let nowYear = Calendar.current.component(.year, from: Date())
        return Array(Set(index.availableYears + [initialYear, nowYear])).sorted(by: >)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(yearsList, id: \.self) { yr in
                                let active = yr == browsingYear
                                Button {
                                    SensoryFeedbackService.shared.selection()
                                    browsingYear = yr
                                } label: {
                                    Text("\(String(yr)) 年")
                                        .font(.system(size: 13.5, weight: active ? .bold : .medium, design: .rounded))
                                        .foregroundColor(active ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 7)
                                        .background(active ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    let columns = [
                        GridItem(.flexible(), spacing: 10),
                        GridItem(.flexible(), spacing: 10),
                        GridItem(.flexible(), spacing: 10)
                    ]

                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(1...12, id: \.self) { month in
                            let bucket = index.bucket(year: browsingYear, month: month)
                            let isCurrent = (browsingYear == initialYear && month == selectedMonth)

                            Button {
                                SensoryFeedbackService.shared.lightTap()
                                onSelectMonth(browsingYear, month)
                            } label: {
                                VStack(spacing: 6) {
                                    FolioMiniMonthCanvasView(
                                        bucket: bucket,
                                        year: browsingYear,
                                        month: month,
                                        isDark: isDark
                                    )
                                    .frame(height: 76)
                                    .frame(maxWidth: .infinity)
                                    .background(isDark ? Color(hex: 0x19221D) : Color(hex: 0xFBF8F1))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(
                                                isCurrent ? BotanicalTheme.primary : BotanicalTheme.border,
                                                lineWidth: isCurrent ? 1.5 : 0.8
                                            )
                                    )

                                    HStack(spacing: 4) {
                                        Text("\(month)月")
                                            .font(.system(size: 12.5, weight: .bold))
                                            .foregroundColor(BotanicalTheme.textPrimary)
                                        Spacer()
                                        Text(bucket.map { "\($0.activeDayCount)天" } ?? "留白")
                                            .font(.system(size: 10.5, weight: .medium))
                                            .foregroundColor(bucket != nil ? BotanicalTheme.primaryDark : BotanicalTheme.textHint)
                                    }
                                    .padding(.horizontal, 2)
                                }
                                .padding(8)
                                .background(BotanicalTheme.surface.opacity(0.85))
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                        }
                    }
                }
                .padding(18)
            }
            .background((isDark ? Color(hex: 0x121915) : Color(hex: 0xF7F4EC)).ignoresSafeArea())
            .navigationTitle("年度风物目录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("收起") { dismiss() }
                        .foregroundColor(BotanicalTheme.primary)
                }
            }
        }
    }
}

// MARK: - 「拾遗夹」：只展已拥有美好的无灰锁图鉴 Sheet

private struct FolioCollectionDrawerSheet: View {
    let unlockedCollectibles: [EcoCollectibleState]
    let nextHintCollectible: EcoCollectibleState?
    let unlockedTreeCount: Int
    let activeTreeIndex: Int
    let activeTreeSteps: Int
    let activeEcoCount: Int
    let activeLeafCount: Int
    let fortunes: [MicroFortuneSlip]
    let isDark: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var inspectingCollectible: EcoCollectibleState? = nil
    @State private var inspectingTerrariumSpecies: Int? = nil
    @State private var viewingFortune: MicroFortuneSlip? = nil

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // 1. 拾遗博物片（绝无灰锁网格、绝无稀缺度筛选，只展已拥有的美好）
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("拾遗博物片")
                                .font(.system(size: 16, weight: .heavy, design: .rounded))
                                .foregroundColor(BotanicalTheme.textPrimary)
                            Spacer()
                            Text("已收入 \(unlockedCollectibles.count) 件")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(BotanicalTheme.primaryDark)
                        }

                        if unlockedCollectibles.isEmpty {
                            Text("迈出第一件小事并落印后，小圆雀就会替你衔回第一张暗房拾遗贴画。")
                                .font(.system(size: 13))
                                .foregroundColor(BotanicalTheme.textSecondary)
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(BotanicalTheme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        } else {
                            let columns = [
                                GridItem(.flexible(), spacing: 12),
                                GridItem(.flexible(), spacing: 12)
                            ]
                            LazyVGrid(columns: columns, spacing: 12) {
                                ForEach(unlockedCollectibles) { item in
                                    Button {
                                        SensoryFeedbackService.shared.lightTap()
                                        inspectingCollectible = item
                                    } label: {
                                        MuseumPhotoStickerCard(state: item, isDark: isDark)
                                    }
                                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                                }
                            }
                        }

                        // 末尾只留 1 张极轻浅虚线好奇小纸签（绝不铺灰锁矩阵）
                        if let next = nextHintCollectible {
                            HStack(spacing: 8) {
                                Image(systemName: "bird")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.primary)
                                Text("下一枚可能在路上：《\(next.spec.name)》 · \(next.spec.unlockRule)")
                                    .font(.system(size: 12))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(BotanicalTheme.surface.opacity(0.65))
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .stroke(BotanicalTheme.borderStrong, style: StrokeStyle(lineWidth: 0.9, dash: [5, 4]))
                            )
                        }
                    }

                    // 2. 卷首森境摄影贴画
                    VStack(alignment: .leading, spacing: 10) {
                        Text("森境摄影卡")
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(0..<max(1, unlockedTreeCount), id: \.self) { idx in
                                    let sp = ForestTreeCatalog.species(forTreeIndex: idx)
                                    let frameColor = isDark ? Color(hex: 0x26312B) : Color(hex: 0xFFFDF8)
                                    Button {
                                        SensoryFeedbackService.shared.lightTap()
                                        inspectingTerrariumSpecies = idx
                                    } label: {
                                        VStack(alignment: .leading, spacing: 6) {
                                            Image("TerrariumMovie\(idx % 6)")
                                                .resizable()
                                                .interpolation(.high)
                                                .scaledToFill()
                                                .frame(width: 132, height: 104)
                                                .clipped()
                                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                                .padding(4)
                                                .background(frameColor)
                                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                            Text(ForestTreeCatalog.speciesTitle(forTreeIndex: idx))
                                                .font(.system(size: 12.5, weight: .bold))
                                                .foregroundColor(BotanicalTheme.textPrimary)
                                                .lineLimit(1)
                                            Text(idx == unlockedTreeCount - 1 ? "当前 \(activeTreeSteps)/\(ForestTreeCatalog.stepsPerTree) 步" : sp.animalName)
                                                .font(.system(size: 10.5))
                                                .foregroundColor(BotanicalTheme.textSecondary)
                                        }
                                        .padding(9)
                                        .background(BotanicalTheme.surface)
                                        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                                    }
                                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                                }
                            }
                        }
                    }

                    // 3. 折角松弛签书签（只展示已抽到的签）
                    if !fortunes.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("折角松弛签书签（\(fortunes.count)）")
                                .font(.system(size: 16, weight: .heavy, design: .rounded))
                                .foregroundColor(BotanicalTheme.textPrimary)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 10) {
                                    ForEach(fortunes) { slip in
                                        Button {
                                            SensoryFeedbackService.shared.lightTap()
                                            viewingFortune = slip
                                        } label: {
                                            VStack(alignment: .leading, spacing: 5) {
                                                Text(slip.season)
                                                    .font(.system(size: 10, weight: .bold))
                                                    .foregroundColor(BotanicalTheme.primaryDark)
                                                Text(slip.signTitle)
                                                    .font(.system(size: 13.5, weight: .bold))
                                                    .foregroundColor(BotanicalTheme.textPrimary)
                                                    .lineLimit(1)
                                                Text("宜：\(slip.yiText)")
                                                    .font(.system(size: 11))
                                                    .foregroundColor(BotanicalTheme.textSecondary)
                                                    .lineLimit(1)
                                            }
                                            .frame(width: 146, alignment: .leading)
                                            .padding(11)
                                            .background(BotanicalTheme.surface)
                                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .stroke(BotanicalTheme.border, lineWidth: 0.8)
                                            )
                                        }
                                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(18)
            }
            .background((isDark ? Color(hex: 0x121915) : Color(hex: 0xF7F4EC)).ignoresSafeArea())
            .navigationTitle("拾遗夹")
            .navigationBarTitleDisplayMode(.inline)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ui_snapshot_ready_gallery")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("收起") { dismiss() }
                        .foregroundColor(BotanicalTheme.primary)
                }
            }
            .sheet(item: $inspectingCollectible) { item in
                CollectiblePhotoInspectSheet(state: item)
                    .preferredColorScheme(.dark)
                    .liquidGlassSheet(detents: [.large], cornerRadius: 32)
            }
            .sheet(isPresented: Binding(
                get: { inspectingTerrariumSpecies != nil },
                set: { if !$0 { inspectingTerrariumSpecies = nil } }
            )) {
                if let sIdx = inspectingTerrariumSpecies {
                    TerrariumInspectSheet(
                        speciesIndex: sIdx,
                        visibleLeafCount: sIdx == activeTreeIndex ? activeLeafCount : ForestTreeCatalog.stepsPerTree,
                        ecoUnlockedCount: sIdx == activeTreeIndex ? activeEcoCount : 5
                    )
                    .preferredColorScheme(.dark)
                    .liquidGlassSheet(detents: [.large], cornerRadius: 32)
                }
            }
            .sheet(item: $viewingFortune) { slip in
                FortuneDetailModalCard(slip: slip)
                    .liquidGlassSheet(detents: [.medium], cornerRadius: 30)
            }
        }
    }
}

// MARK: - 静谧暗房大赏玩 Sheet（点开贴画才进入暗房轻倾赏光）

private struct CollectiblePhotoInspectSheet: View {
    let state: EcoCollectibleState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let rarityColor = Color(hex: state.spec.rarity.accentHex)
        VStack(spacing: 16) {
            HStack {
                Text(state.spec.rarity.badgeText)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(rarityColor)
                    .padding(.horizontal, 10)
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
                            colors: [rarityColor.opacity(0.28), Color(hex: 0x090B0A)],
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
                    isDark: true
                )
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))

                VStack {
                    Spacer()
                    Text("单指轻倾可多角度赏光 · 双指缩放")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Color(hex: 0xA8B5AD))
                        .padding(.bottom, 12)
                }
                .allowsHitTesting(false)
            }
            .frame(height: 290)
            .padding(.horizontal, 20)

            VStack(alignment: .leading, spacing: 10) {
                Text(state.spec.name)
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundColor(Color(hex: 0xF2F5F0))

                Text(state.spec.subtitle)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(Color(hex: 0xA8B5AD))

                Text(state.spec.story)
                    .font(.system(size: 14))
                    .foregroundColor(Color(hex: 0xCBD5CE))
                    .lineSpacing(4)

                Divider().overlay(Color.white.opacity(0.12))

                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(rarityColor)
                    Text(state.inscribedStepText ?? "已收藏进你的森境风物帖")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(rarityColor)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(hex: 0x141B17))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.white.opacity(0.10), lineWidth: 1))
            .padding(.horizontal, 20)

            Spacer()
        }
        .background(Color(hex: 0x090B0A).ignoresSafeArea())
    }
}

private struct TerrariumInspectSheet: View {
    let speciesIndex: Int
    let visibleLeafCount: Int
    let ecoUnlockedCount: Int
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let sp = ForestTreeCatalog.species(forTreeIndex: speciesIndex)
        VStack(spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ForestTreeCatalog.speciesTitle(forTreeIndex: speciesIndex))
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundColor(Color(hex: 0xF2F5F0))
                    Text(sp.biomeTagline)
                        .font(.system(size: 12))
                        .foregroundColor(Color(hex: 0xA8B5AD))
                }
                Spacer()
                Button("收起") { dismiss() }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primary)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)

            Terrarium3DSceneView(
                speciesIndex: speciesIndex,
                visibleLeafCount: visibleLeafCount,
                ecoUnlockedCount: ecoUnlockedCount,
                isDark: true
            )
            .frame(height: 360)

            Text("单指轻倾可从不同角度观察微光生态球 · 双指缩放")
                .font(.system(size: 12))
                .foregroundColor(Color(hex: 0xA8B5AD))

            Spacer()
        }
        .background(Color(hex: 0x090B0A).ignoresSafeArea())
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
