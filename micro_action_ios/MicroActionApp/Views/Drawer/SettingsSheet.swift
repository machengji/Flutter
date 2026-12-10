import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// 标准 JSON 备份文件文档（支持原生 iOS「文件」App 导出与 iCloud 云盘保存）
struct TinyStepBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var jsonString: String

    init(jsonString: String = "{}") {
        self.jsonString = jsonString
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              let text = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.jsonString = text
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let data = Data(jsonString.utf8)
        return FileWrapper(regularFileWithContents: data)
    }
}

/// 数据管理与苹果生态同步设置（原生 JSON 文件导入/导出 + 液态玻璃卡片界面，无任何外部 Key 入口）
struct SettingsSheet: View {
    enum SectionAnchor: String, Hashable {
        case backupSync
        case relaxCustom
        case customAi
    }

    var initialSection: SectionAnchor? = nil

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService
    @Environment(\.dismiss) private var dismiss

    @State private var exportDocument: TinyStepBackupDocument? = nil
    @State private var showFileExporter: Bool = false
    @State private var showFileImporter: Bool = false
    @State private var pendingImportText: String? = nil
    @State private var pendingImportFileName: String = ""
    @State private var showRestoreConfirm: Bool = false
    @State private var feedbackMessage: String? = nil
    @State private var feedbackIsError: Bool = false
    @State private var isSyncingReminders: Bool = false
    @State private var customBaseUrl: String = ""
    @State private var customModel: String = ""
    @State private var customApiKey: String = ""
    @State private var isTestingAi: Bool = false
    @State private var fetchedModels: [String] = []
    @State private var isFetchingModels: Bool = false
    @State private var selectedHapticProfile: HapticProfile = SensoryFeedbackService.shared.currentProfile
    @State private var paywallContext: ProPaywallContext? = nil
    @State private var newAffirmation: String = ""
    @State private var newRitual: String = ""
    @State private var relaxReminderEnabled: Bool = RelaxationGuardService.shared.isEnabled
    @State private var relaxAnnoyanceLevel: Int = RelaxationGuardService.shared.annoyanceLevel

    private var defaultExportFileName: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmm"
        return "微步备份_\(formatter.string(from: Date()))"
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    if let msg = feedbackMessage {
                        HStack(spacing: 10) {
                            Image(systemName: feedbackIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(feedbackIsError ? BotanicalTheme.danger : BotanicalTheme.primary)
                            Text(msg)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundColor(BotanicalTheme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .liquidGlassCard(
                            cornerRadius: 18,
                            tint: feedbackIsError ? BotanicalTheme.danger : BotanicalTheme.primaryLight,
                            interactive: false,
                            shadowRadius: 8
                        )
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    // 1. 本地 JSON 文件备份与恢复（核心原生文件交互）
                    VStack(alignment: .leading, spacing: 12) {
                        sectionTitle("本地 JSON 文件备份与恢复", icon: "folder.badge.gearshape")

                        Button {
                            SensoryFeedbackService.shared.selection()
                            do {
                                let json = try appState.exportBackupJSON()
                                exportDocument = TinyStepBackupDocument(jsonString: json)
                                showFileExporter = true
                            } catch {
                                showFeedback("导出失败：\(error.localizedDescription)", isError: true)
                            }
                        } label: {
                            glassActionRow(
                                icon: "square.and.arrow.up.fill",
                                iconColor: BotanicalTheme.primary,
                                title: "导出 JSON 备份文件",
                                subtitle: "保存至 iPhone「文件」或 iCloud 云盘"
                            )
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))

                        Divider().opacity(0.45)

                        Button {
                            SensoryFeedbackService.shared.selection()
                            showFileImporter = true
                        } label: {
                            glassActionRow(
                                icon: "doc.badge.arrow.up.fill",
                                iconColor: BotanicalTheme.secondaryDark,
                                title: "从 JSON 文件恢复数据",
                                subtitle: "从「文件」App 选取 .json 备份一键还原"
                            )
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
                    }
                    .padding(18)
                    .liquidGlassCard(cornerRadius: 24, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 12)
                    .id(SectionAnchor.backupSync)

                    // 2. 苹果全家桶生态（Pro）
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 6) {
                            sectionTitle("苹果全家桶生态", icon: "applelogo")
                            proTag
                            Spacer()
                        }

                        Toggle(isOn: Binding(
                            get: { proStore.isPro && appState.twoWayRemindersSync },
                            set: { newVal in
                                if !proStore.isPro {
                                    paywallContext = .appleReminders
                                } else {
                                    appState.setTwoWayRemindersSync(newVal)
                                }
                            }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("iOS 提醒事项双向同步")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                Text("自动同步待办愿望与系统提醒事项状态")
                                    .font(.system(size: 12))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                            }
                        }
                        .tint(BotanicalTheme.primary)

                        Divider().opacity(0.45)

                        Toggle(isOn: Binding(
                            get: { proStore.isPro && appState.autoCalendarFootprint },
                            set: { newVal in
                                if !proStore.isPro {
                                    paywallContext = .appleCalendar
                                } else {
                                    appState.setAutoCalendarFootprint(newVal)
                                }
                            }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("完成足迹自动记入系统日历")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                Text("每次打卡后在专属日历留下成长足迹")
                                    .font(.system(size: 12))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                            }
                        }
                        .tint(BotanicalTheme.primary)

                        Divider().opacity(0.45)

                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            if !proStore.isPro {
                                paywallContext = .appleReminders
                                return
                            }
                            isSyncingReminders = true
                            Task {
                                let res = await appState.syncWithAppleReminders()
                                await MainActor.run {
                                    isSyncingReminders = false
                                    showFeedback("双向同步完成：导入 \(res.imported) 项，同步完成 \(res.completed) 项", isError: false)
                                }
                            }
                        } label: {
                            HStack(spacing: 10) {
                                if isSyncingReminders {
                                    ProgressView()
                                        .tint(.white)
                                        .scaleEffect(0.85)
                                } else {
                                    Image(systemName: "arrow.triangle.2.circlepath")
                                        .font(.system(size: 14, weight: .bold))
                                }
                                Text(isSyncingReminders ? "正在同步系统提醒事项..." : "立即双向对齐系统提醒列表")
                                    .font(.system(size: 14.5, weight: .bold))
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(BotanicalTheme.primaryGradient)
                            .clipShape(Capsule())
                            .shadow(color: BotanicalTheme.primary.opacity(0.24), radius: 10, y: 4)
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                        .disabled(isSyncingReminders)
                    }
                    .padding(18)
                    .liquidGlassCard(cornerRadius: 24, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 12)

                    Group {
                        // 2.5 外观模式（跟随系统 / 清晨森雾 / 深森月夜）
                        appearanceModeCard

                        // 3. 触觉与微音效（3套震动性格 + 音画触同频微音效 + 3套风格包）
                        hapticSensoryCard

                        // 3.5 6 维智能反焦虑轻提醒与防打扰退避开关
                        relaxGuardControlCard
                            .id(SectionAnchor.relaxCustom)

                        // 3.8 庆祝节奏（智能分层默认 / 每步完整仪式 / 轻盈免打扰）
                        celebrationRhythmCard

                        // 4. 庆祝焦点内容概率（温柔夸夸 / 今日松弛签 / 轻松一笑）
                        CelebrationRatioControlCard(useLiquidGlass: true)

                        // 5. 庆祝海报布局样式切换
                        celebrationLayoutControlCard

                        // 6. 庆祝页面皮肤（随机轮换 / 固定选择，4 套 1B+ 莫兰迪卡面）
                        themeSkinCard

                        // 7. 我的庆祝微动作（随机提示 / 固定招牌单选 + 自定义）
                        celebrationRitualCard

                        // 8. 专属庆祝语 / 小奖励
                        customAffirmationsCard

                        // 9. 庆祝语料来源（在线纯净诗文源 / 仅本地离线库）
                        quoteSourceControlCard

                        // 10. 自定义 AI 接口（自带 API / Key / 模型，纯本地存储直连）
                        customAiConfigCard
                            .id(SectionAnchor.customAi)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .liquidSheetCanvasBackground()
            .navigationTitle("设置")
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ui_snapshot_ready_settings")
            .onAppear {
                let cfg = AiApiConfig.load()
                customBaseUrl = cfg.baseURL
                customModel = cfg.model
                customApiKey = cfg.apiKey
                selectedHapticProfile = SensoryFeedbackService.shared.currentProfile
                SensoryFeedbackService.shared.chargeSoundEnabled = appState.soundEnabled
                relaxReminderEnabled = RelaxationGuardService.shared.isEnabled
                relaxAnnoyanceLevel = RelaxationGuardService.shared.annoyanceLevel
                if let target = initialSection {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                        withAnimation(BotanicalMotion.fluidSwitch) {
                            proxy.scrollTo(target, anchor: .top)
                        }
                    }
                }
            }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        SensoryFeedbackService.shared.lightTap()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundColor(BotanicalTheme.primary)
                }
            }
            .fileExporter(
                isPresented: $showFileExporter,
                document: exportDocument,
                contentType: .json,
                defaultFilename: defaultExportFileName
            ) { result in
                switch result {
                case .success(let url):
                    showFeedback("已成功导出备份文件：\(url.lastPathComponent)", isError: false)
                case .failure(let error):
                    showFeedback("导出已取消或失败：\(error.localizedDescription)", isError: true)
                }
            }
            .sheet(isPresented: $showFileImporter) {
                NativeJSONDocumentPicker { url in
                    showFileImporter = false
                    handleImportedURL(url)
                } onCancel: {
                    showFileImporter = false
                }
                .ignoresSafeArea()
            }
            .confirmationDialog(
                "确认从「\(pendingImportFileName)」恢复数据？",
                isPresented: $showRestoreConfirm,
                titleVisibility: .visible
            ) {
                Button("确认覆盖并恢复数据", role: .destructive) {
                    guard let jsonText = pendingImportText else { return }
                    do {
                        try appState.importBackupJSON(jsonText)
                        SensoryFeedbackService.shared.selection()
                        showFeedback("已从「\(pendingImportFileName)」成功恢复全部数据", isError: false)
                    } catch {
                        showFeedback("JSON 格式无效或恢复失败：\(error.localizedDescription)", isError: true)
                    }
                    pendingImportText = nil
                }
                Button("取消", role: .cancel) {
                    pendingImportText = nil
                }
            } message: {
                Text("将使用所选 JSON 文件中的愿望、微习惯、时间锚点与成长树记录覆盖当前本地数据。")
            }
        }
        .sheet(item: $paywallContext) { ctx in
            ProPaywallSheet(context: ctx)
        }
        .liquidGlassSheet(detents: [.large], cornerRadius: 34)
    }

    private func handleImportedURL(_ fileURL: URL) {
        let accessed = fileURL.startAccessingSecurityScopedResource()
        defer {
            if accessed { fileURL.stopAccessingSecurityScopedResource() }
        }
        do {
            let data = try Data(contentsOf: fileURL)
            guard let text = String(data: data, encoding: .utf8), !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                showFeedback("所选文件为空或不是有效的 UTF-8 JSON 文件", isError: true)
                return
            }
            // 预先校验是否为合法 JSON 结构
            _ = try JSONSerialization.jsonObject(with: data)
            pendingImportText = text
            pendingImportFileName = fileURL.lastPathComponent
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                showRestoreConfirm = true
            }
        } catch {
            showFeedback("读取或解析 JSON 文件失败：\(error.localizedDescription)", isError: true)
        }
    }

    private func showFeedback(_ message: String, isError: Bool) {
        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
            feedbackIsError = isError
            feedbackMessage = message
        }
    }

    private func sectionTitle(_ title: String, icon: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundColor(BotanicalTheme.primary)
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)
        }
    }

    private func glassActionRow(icon: String, iconColor: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: 13) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(iconColor)
                .frame(width: 40, height: 40)
                .background(iconColor.opacity(0.13))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textHint)
        }
        .contentShape(Rectangle())
    }

    private var proTag: some View {
        Text("PRO")
            .font(.system(size: 9, weight: .heavy))
            .foregroundColor(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(BotanicalTheme.accentWarm)
            .clipShape(Capsule())
    }

    private var appearanceModeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("外观模式", icon: "circle.lefthalf.filled")

            Picker(
                "外观模式",
                selection: Binding(
                    get: { appState.appearanceMode },
                    set: { mode in
                        SensoryFeedbackService.shared.selection()
                        appState.setAppearanceMode(mode)
                    }
                )
            ) {
                ForEach(AppAppearanceMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            Text("全站画卷、一封信、成长树与庆祝卡均原生支持清晨森雾与深森月夜护眼双模。")
                .font(.system(size: 11.5))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3)
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 24, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 12)
    }

    private var celebrationRhythmCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("庆祝节奏", icon: "rosette")

            Picker(
                "庆祝节奏",
                selection: Binding(
                    get: { appState.celebrationRhythmMode },
                    set: { mode in
                        SensoryFeedbackService.shared.selection()
                        appState.setCelebrationRhythmMode(mode)
                    }
                )
            ) {
                ForEach(CelebrationRhythmMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            Text(appState.celebrationRhythmMode.subtitle)
                .font(.system(size: 11.5))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3)
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 24, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 12)
    }

    private var hapticSensoryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("触觉与感官体验", icon: "waveform.path.ecg")

            VStack(alignment: .leading, spacing: 6) {
                Text("按住蓄力震动性格（点击可试震）")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)

                HStack(spacing: 8) {
                    ForEach(HapticProfile.allCases) { profile in
                        let isSelected = (selectedHapticProfile == profile)
                        Button {
                            selectedHapticProfile = profile
                            SensoryFeedbackService.shared.previewProfile(profile, soundPack: appState.soundPack)
                        } label: {
                            Text(profile.displayName)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.primary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(isSelected ? BotanicalTheme.primary : BotanicalTheme.primarySoft)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                    }
                }

                Text(selectedHapticProfile.subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }

            Divider().opacity(0.45)

            Toggle(isOn: Binding(
                get: { appState.soundEnabled },
                set: { newVal in
                    appState.setSoundEnabled(newVal)
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("音画触同频微音效")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text("按住蓄力随震动音高攀升，遵守系统静音键")
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .tint(BotanicalTheme.primary)

            if appState.soundEnabled {
                VStack(alignment: .leading, spacing: 6) {
                    Text("庆祝音效风格包")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textSecondary)

                    HStack(spacing: 8) {
                        ForEach(CelebrationSoundPack.allCases) { pack in
                            let selected = appState.soundPack == pack
                            Button {
                                appState.setSoundPack(pack)
                                SensoryFeedbackService.shared.celebrateGrand(soundEnabled: true, soundPack: pack)
                            } label: {
                                Text(pack.name)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(selected ? BotanicalTheme.onPrimary : BotanicalTheme.primary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(selected ? BotanicalTheme.primary : BotanicalTheme.primarySoft)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                        }
                    }
                }
            }
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 24, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 12)
    }

    private var relaxGuardControlCard: some View {
        let assessment = appState.latestCompanionAssessment
        let state = RelaxationGuardService.shared.loadCompanionState()
        return VStack(alignment: .leading, spacing: 12) {
            sectionTitle("智能放松轻提醒", icon: "leaf.fill")

            Toggle(isOn: Binding(
                get: { relaxReminderEnabled },
                set: { newVal in
                    SensoryFeedbackService.shared.lightTap()
                    relaxReminderEnabled = newVal
                    RelaxationGuardService.shared.isEnabled = newVal
                    appState.refreshCompanionAssessment()
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("8 维感知焦虑与自我关怀轻提醒")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text("覆盖减压、拆小步、小事庆祝、久别零欠账软重启与 60 秒自我关怀等 8 类信号；同类每日至多 1 次，忽略自动降频")
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(BotanicalTheme.primary)

            if let a = assessment {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("当前压力与阻力分 \(a.totalScore) / 门槛 \(a.threshold)")
                            .font(.system(size: 11.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Spacer()
                        Text(a.primarySignal?.label ?? "节奏平稳")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }

                    if a.signals.isEmpty {
                        Text("当前清单轻盈平稳，暂未检测到焦虑积压或卡壳信号")
                            .font(.system(size: 11.5))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    } else {
                        ForEach(a.signals.prefix(3)) { sig in
                            HStack {
                                Text(sig.summary)
                                    .font(.system(size: 11.5))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                                    .lineLimit(1)
                                Spacer()
                                Text("+\(sig.score)")
                                    .font(.system(size: 11, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundColor(BotanicalTheme.primary)
                            }
                        }
                    }

                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        let tip = appState.triggerManualCompanionCheck()
                        showFeedback(tip, isError: false)
                    } label: {
                        Label("按当前状态试评一次", systemImage: "arrow.clockwise")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(BotanicalTheme.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                    .padding(.top, 2)
                }
                .padding(12)
                .background(BotanicalTheme.surfaceMuted.opacity(0.82))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            if relaxReminderEnabled && (relaxAnnoyanceLevel > 0 || state.quietLevel > 0) {
                Divider().opacity(0.45)
                HStack(spacing: 10) {
                    Text("已自动降频（安静等级 \(max(relaxAnnoyanceLevel, state.quietLevel))/4）")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                    Spacer()
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        RelaxationGuardService.shared.resetAdaptiveState()
                        relaxAnnoyanceLevel = RelaxationGuardService.shared.annoyanceLevel
                        appState.refreshCompanionAssessment()
                        showFeedback("已恢复默认灵敏度并重置冷却计时", isError: false)
                    } label: {
                        Text("恢复默认灵敏度")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                }
            }
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 24, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 12)
    }

    private var themeSkinCard: some View {
        let posterPresets: [(index: Int, name: String, imageName: String, badgeColor: Color)] = [
            (0, "晨光山丘", "CanopyCardMorningHills", Color(hex: 0x1B5E42)),
            (1, "深森月夜", "CanopyCardMoonlitPines", Color(hex: 0xC9A762)),
            (2, "暖杏花环", "CanopyCardApricotWreath", Color(hex: 0xC97B5A)),
            (3, "暖阳山谷", "CanopyCardSunlitValley", Color(hex: 0x1B6B66))
        ]

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                sectionTitle("庆祝页面皮肤", icon: "paintpalette.fill")
                Spacer()
                Text(appState.isCelebrationRandomStyle ? "每次自动轮换" : "已固定样式")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(BotanicalTheme.textHint)
            }

            Picker("切换方式", selection: Binding(
                get: { appState.isCelebrationRandomStyle },
                set: { newVal in
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                        appState.setCelebrationPosterMode(isRandom: newVal)
                    }
                }
            )) {
                Text("随机轮换").tag(true)
                Text("固定选择").tag(false)
            }
            .pickerStyle(.segmented)

            if appState.isCelebrationRandomStyle {
                Text("每次打卡将自动从「晨光山丘 / 深森月夜 / 暖杏花环 / 暖阳山谷」4 套莫兰迪卡面中抽取呈现。")
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(3)
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(posterPresets, id: \.index) { item in
                        let selected = appState.fixedCelebrationStyleIndex == item.index
                        Button {
                            SensoryFeedbackService.shared.selection()
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                appState.setCelebrationPosterMode(isRandom: false, fixedIndex: item.index)
                            }
                        } label: {
                            ZStack(alignment: .bottomLeading) {
                                Image(item.imageName)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(height: 82)
                                    .frame(maxWidth: .infinity)
                                    .clipped()

                                Text(item.name)
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color(hex: 0x121C17).opacity(0.62))
                                    .clipShape(Capsule())
                                    .padding(6)

                                if selected {
                                    VStack {
                                        HStack {
                                            Spacer()
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.system(size: 15, weight: .bold))
                                                .foregroundColor(.white)
                                                .background(Circle().fill(item.badgeColor).padding(2))
                                                .padding(6)
                                        }
                                        Spacer()
                                    }
                                }
                            }
                            .frame(height: 82)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(selected ? item.badgeColor : BotanicalTheme.border, lineWidth: selected ? 2.2 : 1)
                            )
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                    }
                }
                .transition(.opacity)
            }
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 24, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 12)
    }

    private var celebrationRitualCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                sectionTitle("我的庆祝微动作", icon: "sun.max.fill")
                Spacer()
                Text(appState.isCelebrationRitualRandom ? "已启用 \(appState.enabledCelebrationRituals.count) 项" : "已固定招牌动作")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(BotanicalTheme.textHint)
            }

            Text("按住共振或火漆落印的 0.7 秒内同步做这个小动作，帮大脑记住此刻的轻松感")
                .font(.system(size: 11.5))
                .foregroundColor(BotanicalTheme.textSecondary)

            Picker("提示方式", selection: Binding(
                get: { appState.isCelebrationRitualRandom },
                set: { newVal in
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        appState.setCelebrationRitualMode(isRandom: newVal)
                    }
                }
            )) {
                Text("随机提示").tag(true)
                Text("固定招牌").tag(false)
            }
            .pickerStyle(.segmented)

            VStack(spacing: 7) {
                ForEach(appState.allCelebrationRituals, id: \.self) { ritual in
                    let isCustom = appState.customCelebrationRituals.contains(ritual)
                    let isSelected = appState.isCelebrationRitualRandom
                        ? appState.enabledCelebrationRituals.contains(ritual)
                        : (appState.fixedCelebrationRitual == ritual)

                    HStack(spacing: 8) {
                        Button {
                            SensoryFeedbackService.shared.selection()
                            withAnimation(.spring(response: 0.24, dampingFraction: 0.84)) {
                                if appState.isCelebrationRitualRandom {
                                    appState.toggleCelebrationRitual(ritual)
                                } else {
                                    appState.setCelebrationRitualMode(isRandom: false, fixed: ritual)
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(isSelected ? BotanicalTheme.primary : BotanicalTheme.textHint)
                                Text(ritual)
                                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                                    .foregroundColor(isSelected ? BotanicalTheme.textPrimary : BotanicalTheme.textSecondary)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 4)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if isCustom {
                            Button {
                                SensoryFeedbackService.shared.selection()
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    appState.deleteCustomCelebrationRitual(ritual)
                                }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 14))
                                    .foregroundColor(BotanicalTheme.textHint.opacity(0.7))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(isSelected ? BotanicalTheme.primarySoft.opacity(0.45) : BotanicalTheme.surfaceMuted.opacity(0.75))
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
            }

            HStack(spacing: 8) {
                TextField("添加你的专属庆祝动作，如：打个响指微笑", text: $newRitual)
                    .font(.system(size: 12.5))
                    .submitLabel(.done)
                    .onSubmit { submitCustomRitual() }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(BotanicalTheme.surfaceMuted)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                Button {
                    submitCustomRitual()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 34, height: 34)
                        .background(newRitual.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? BotanicalTheme.textHint.opacity(0.4) : BotanicalTheme.primary)
                        .clipShape(Circle())
                }
                .disabled(newRitual.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 24, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 12)
    }

    private func submitCustomRitual() {
        let trimmed = newRitual.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        SensoryFeedbackService.shared.lightTap()
        appState.addCustomCelebrationRitual(trimmed)
        newRitual = ""
    }

    private var customAffirmationsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("专属庆祝语 / 小奖励", icon: "quote.bubble.fill")

            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primary.opacity(0.8))

                TextField("添加专属庆祝语或小奖励", text: $newAffirmation)
                    .font(.system(size: 13.5))
                    .submitLabel(.done)
                    .onSubmit { submitAffirmation() }

                if !newAffirmation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button {
                        submitAffirmation()
                    } label: {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 26, height: 26)
                            .background(BotanicalTheme.primary)
                            .clipShape(Circle())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.90))
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 42)
            .background(BotanicalTheme.surfaceMuted)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(BotanicalTheme.primary.opacity(0.22), lineWidth: 1)
            )

            if !appState.customAffirmations.isEmpty {
                VStack(spacing: 6) {
                    ForEach(appState.customAffirmations, id: \.self) { item in
                        HStack {
                            Text(item)
                                .font(.system(size: 13.5))
                                .foregroundColor(BotanicalTheme.textPrimary)
                            Spacer()
                            Button {
                                SensoryFeedbackService.shared.selection()
                                appState.removeCustomAffirmation(item)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textHint)
                                    .padding(4)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(BotanicalTheme.primary.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
            }
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 24, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 12)
    }

    private func submitAffirmation() {
        let trimmed = newAffirmation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        SensoryFeedbackService.shared.selection()
        appState.addCustomAffirmation(trimmed)
        newAffirmation = ""
    }

    private var celebrationLayoutControlCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("庆祝海报布局样式", icon: "sun.max.fill")

            Picker(
                "海报布局",
                selection: Binding(
                    get: { appState.celebrationLayoutStyle },
                    set: { newStyle in
                        appState.setCelebrationLayoutStyle(newStyle)
                    }
                )
            ) {
                ForEach(CelebrationLayoutStyle.allCases, id: \.self) { style in
                    Text(style.displayName).tag(style)
                }
            }
            .pickerStyle(.segmented)

            Text(
                {
                    switch appState.celebrationLayoutStyle {
                    case .classicSpotlight:
                        return "森系花信版：经典全卡留白布局，长按共振完成时伴随花瓣涟漪与暖金露珠飞入成长树。"
                    case .classicFirework:
                        return "春风花瓣版：上引文、下仪式底座动静分区，按住底座共振泛起暖金光晕，满格奔涌莫兰迪花瓣雨。"
                    case .waxStamp:
                        return "火漆盖章版：精装手帐棉纸收藏卡，支持单手向右滑印或轻点右侧落印槽 0.34 秒自动盖章，触发箔金微光与水彩暖晕。"
                    }
                }()
            )
            .font(.system(size: 12))
            .foregroundColor(BotanicalTheme.textSecondary)
            .lineSpacing(3)
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 24, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 12)
    }

    private var quoteSourceControlCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("庆祝语料来源", icon: "text.bubble.fill")

            Picker(
                "语料来源",
                selection: Binding(
                    get: { appState.quoteSourceMode },
                    set: { newMode in
                        appState.setQuoteSourceMode(newMode)
                    }
                )
            ) {
                ForEach(QuoteSourceMode.allCases, id: \.self) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            Text(
                appState.quoteSourceMode == .localOnly
                    ? "默认启用内置 10,800+ 条四大独立压缩词库（彩虹屁 / 微甜情话 / 双段冷笑话 / 真实名人名言与诗词），0 网络延迟、64 条跨重启去重防复读。"
                    : "在内置万条离线语料库基础上，有网时按 20% 概率穿插今日诗词、一言文学与双段冷笑话作为新鲜补充，离线瞬间切回本地库。"
            )
            .font(.system(size: 12))
            .foregroundColor(BotanicalTheme.textSecondary)
            .lineSpacing(3)
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 24, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 12)
    }

    private var customAiConfigCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                sectionTitle("自定义 AI 接口（自带 Key）", icon: "key.fill")
                proTag
                Spacer()
                if !customApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("已配置")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                }
            }

            if !proStore.isPro {
                HStack(spacing: 8) {
                    Image(systemName: "crown.fill")
                        .font(.system(size: 12))
                        .foregroundColor(Color(hex: 0xC68314))
                    Text("需升级微步 Pro 后启用全站 AI 能力")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Spacer()
                    Button("去升级") {
                        SensoryFeedbackService.shared.lightTap()
                        paywallContext = .customAiApi
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(BotanicalTheme.accentWarm)
                    .clipShape(Capsule())
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(BotanicalTheme.warmBg)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            Text("提示词全内置在本地，升级微步 Pro 后填入个人 API Key 即可使用愿望拆解与 AI 诊断；仅保存在本地设备。")
                .font(.system(size: 12))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3)

            aiProviderPresetBar

            VStack(spacing: 8) {
                aiFieldRow(title: "接口地址 (OpenAI 兼容)", placeholder: "https://api.deepseek.com", text: $customBaseUrl, isSecure: false)
                aiFieldRow(title: "API Key", placeholder: "sk-...", text: $customApiKey, isSecure: true)
                aiFieldRow(title: "模型名称", placeholder: "deepseek-chat（可点下方“获取模型”自动选取）", text: $customModel, isSecure: false)
            }

            availableModelsBar

            HStack(spacing: 10) {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    if !proStore.isPro {
                        paywallContext = .customAiApi
                        return
                    }
                    AiApiConfig(baseURL: customBaseUrl, apiKey: customApiKey, model: customModel).save()
                    showFeedback("自定义 AI 接口配置已保存到本地", isError: false)
                } label: {
                    Text("保存配置")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    if !proStore.isPro {
                        paywallContext = .customAiApi
                        return
                    }
                    AiApiConfig(baseURL: customBaseUrl, apiKey: customApiKey, model: customModel).save()
                    isTestingAi = true
                    Task {
                        do {
                            let reply = try await DeepSeekService().testConnection()
                            await MainActor.run {
                                isTestingAi = false
                                showFeedback("接口测试成功：\(reply)", isError: false)
                            }
                        } catch {
                            await MainActor.run {
                                isTestingAi = false
                                showFeedback("测试失败：\(error.localizedDescription)", isError: true)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        if isTestingAi {
                            ProgressView()
                                .tint(BotanicalTheme.primaryDark)
                                .scaleEffect(0.75)
                        }
                        Text(isTestingAi ? "测试中..." : "测试连接")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                .disabled(isTestingAi)
            }
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 24, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 12)
    }

    private var aiProviderPresetBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(AiProviderPreset.allCases) { preset in
                    let selected = customBaseUrl == preset.baseURL
                    Button {
                        SensoryFeedbackService.shared.selection()
                        customBaseUrl = preset.baseURL
                        customModel = preset.modelName
                        fetchedModels = []
                    } label: {
                        Text(preset.rawValue)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(selected ? .white : BotanicalTheme.primaryDark)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(selected ? BotanicalTheme.primary : BotanicalTheme.primarySoft.opacity(0.75))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var availableModelsBar: some View {
        VStack(alignment: .leading, spacing: 7) {
            availableModelsHeader
            if !fetchedModels.isEmpty {
                availableModelsScroll
            } else {
                Text("填入接口地址与 API Key 后，点击右上角「获取模型」即可自动拉取可用模型（填 OpenAI 兼容地址如 https://api.deepseek.com，勿填 /anthropic）")
                    .font(.system(size: 10.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(2)
            }
        }
        .padding(10)
        .background(BotanicalTheme.surface.opacity(0.65))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(BotanicalTheme.border, lineWidth: 0.8)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var availableModelsHeader: some View {
        HStack {
            Text(fetchedModels.isEmpty ? "在线获取模型列表" : "可用模型（\(fetchedModels.count)）")
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
            Spacer()
            Button {
                fetchModelsForCurrentConfig()
            } label: {
                HStack(spacing: 4) {
                    if isFetchingModels {
                        ProgressView()
                            .scaleEffect(0.6)
                            .tint(BotanicalTheme.primaryDark)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 10, weight: .bold))
                    }
                    Text(isFetchingModels ? "获取中..." : "获取模型")
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 9)
                .padding(.vertical, 4.5)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isFetchingModels)
        }
    }

    private var availableModelsScroll: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Array(fetchedModels.enumerated()), id: \.offset) { _, model in
                    let isChosen = customModel == model
                    Button {
                        SensoryFeedbackService.shared.selection()
                        customModel = model
                    } label: {
                        Text(model)
                            .font(.system(size: 11, weight: isChosen ? .bold : .medium, design: .monospaced))
                            .foregroundColor(isChosen ? .white : BotanicalTheme.textPrimary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(isChosen ? BotanicalTheme.accentWarm : BotanicalTheme.surface)
                            .overlay(
                                Capsule().stroke(isChosen ? Color.clear : BotanicalTheme.border, lineWidth: 0.8)
                            )
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func fetchModelsForCurrentConfig() {
        SensoryFeedbackService.shared.lightTap()
        if !proStore.isPro {
            paywallContext = .customAiApi
            return
        }
        isFetchingModels = true
        Task {
            do {
                let ids = try await DeepSeekService().fetchAvailableModels(
                    baseURL: customBaseUrl,
                    apiKey: customApiKey
                )
                await MainActor.run {
                    isFetchingModels = false
                    if ids.isEmpty {
                        showFeedback("未从 /models 获取到可用模型", isError: true)
                    } else {
                        fetchedModels = ids
                        if customModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !ids.contains(customModel),
                           let first = ids.first {
                            customModel = first
                        }
                        showFeedback("已获取 \(ids.count) 个可用模型，点击即可切换", isError: false)
                    }
                }
            } catch {
                await MainActor.run {
                    isFetchingModels = false
                    showFeedback("获取模型失败：\(error.localizedDescription)", isError: true)
                }
            }
        }
    }

    private func aiFieldRow(title: String, placeholder: String, text: Binding<String>, isSecure: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)

            Group {
                if isSecure {
                    SecureField(placeholder, text: text)
                } else {
                    TextField(placeholder, text: text)
                }
            }
            .font(.system(size: 13))
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .background(BotanicalTheme.surface.opacity(0.92))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(BotanicalTheme.border, lineWidth: 0.9)
            )
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
    }
}

/// 基于 UIKit 原生 UIDocumentPickerViewController 的文件选择器
/// 关键配置：forOpeningContentTypes: [.item] + asCopy: true，确保 iPhone「我的 iPhone」「iCloud 云盘」「下载项」中任意 .json 文件 100% 高亮可选并安全复制到沙盒读取
private struct NativeJSONDocumentPicker: UIViewControllerRepresentable {
    let onPick: (URL) -> Void
    let onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick, onCancel: onCancel)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = false
        picker.shouldShowFileExtensions = true
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: (URL) -> Void
        let onCancel: () -> Void

        init(onPick: @escaping (URL) -> Void, onCancel: @escaping () -> Void) {
            self.onPick = onPick
            self.onCancel = onCancel
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            if let url = urls.first {
                onPick(url)
            } else {
                onCancel()
            }
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onCancel()
        }
    }
}
