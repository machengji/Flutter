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

private enum SettingsSubPage: Hashable {
    case sensory
    case posterAndSkin
    case ratioAndAiPraise
    case ritualsAndQuotes
    case customAi
    case relaxGuard
    case backupSync
    case appleEco
    case smartNow
}

/// 4 大分组二级架构设置中心（首页 1.5 屏清爽一览 + 原生 NavigationStack 右滑返回子页）
struct SettingsSheet: View {
    enum SectionAnchor: String, Hashable {
        case backupSync
        case relaxCustom
        case customAi
        case smartNow
    }

    var initialSection: SectionAnchor? = nil

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService
    @Environment(\.dismiss) private var dismiss

    @State private var navPath = NavigationPath()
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
        "微步备份_\(BotanicalTheme.backupFileTimeFormatter.string(from: Date()))"
    }

    private var smartNowSummaryText: String {
        let assessment = appState.smartNowAssessment
        let shield = appState.autoLowEnergyActivated && appState.dailyEnergyLevel == .low
            ? "护盾已自动开启"
            : (appState.autoLowEnergyEnabled ? "自动护盾待命" : "自动护盾已关")
        return "\(assessment.mood.shortLabel) · \(shield)"
    }

    var body: some View {
        NavigationStack(path: $navPath) {
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 14) {
                    if let msg = feedbackMessage {
                        feedbackBanner(msg)
                    }

                    // 1. 外观与感官（首页直改外观模式 + 触觉音效二级页）
                    settingsGroupCard(title: "外观与感官", icon: "paintbrush.pointed.fill") {
                        VStack(alignment: .leading, spacing: 10) {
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

                            Divider().opacity(0.42)

                            NavigationLink(value: SettingsSubPage.sensory) {
                                navRow(
                                    icon: "waveform.path.ecg",
                                    iconColor: BotanicalTheme.primary,
                                    title: "触觉震动与微音效",
                                    summary: "\(selectedHapticProfile.displayName) · 音效\(appState.soundEnabled ? "开" : "关")"
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // 2. 庆祝与仪式感
                    settingsGroupCard(title: "庆祝与仪式感", icon: "seal.fill") {
                        VStack(spacing: 0) {
                            NavigationLink(value: SettingsSubPage.posterAndSkin) {
                                navRow(
                                    icon: "paintpalette.fill",
                                    iconColor: BotanicalTheme.accentWarm,
                                    title: "海报样式与画境皮肤",
                                    summary: "\(appState.celebrationLayoutStyle.displayName) · \(appState.isCelebrationRandomStyle ? "轮换" : "固定")"
                                )
                            }
                            .buttonStyle(.plain)

                            Divider().opacity(0.42).padding(.vertical, 8)

                            NavigationLink(value: SettingsSubPage.ratioAndAiPraise) {
                                navRow(
                                    icon: "slider.horizontal.3",
                                    iconColor: BotanicalTheme.primaryDark,
                                    title: "内容配比、语料与 AI 夸夸官",
                                    summary: "夸夸 \(appState.rainbowRatio)% · \(appState.enableAiCelebrationPraise ? "AI 启用" : "仅离线")"
                                )
                            }
                            .buttonStyle(.plain)

                            Divider().opacity(0.42).padding(.vertical, 8)

                            NavigationLink(value: SettingsSubPage.ritualsAndQuotes) {
                                navRow(
                                    icon: "quote.bubble.fill",
                                    iconColor: BotanicalTheme.secondaryDark,
                                    title: "我的庆祝微动作与专属语料",
                                    summary: "\(appState.enabledCelebrationRituals.count) 动作 · \(appState.customAffirmations.count) 语料"
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // 3. AI 与温柔陪伴
                    settingsGroupCard(title: "AI 与温柔陪伴", icon: "heart.text.square.fill") {
                        VStack(spacing: 0) {
                            NavigationLink(value: SettingsSubPage.smartNow) {
                                navRow(
                                    icon: "leaf.fill",
                                    iconColor: BotanicalTheme.primary,
                                    title: "此刻 · 本地状态观察与自动护盾",
                                    summary: smartNowSummaryText
                                )
                            }
                            .buttonStyle(.plain)

                            Divider().opacity(0.42).padding(.vertical, 8)

                            NavigationLink(value: SettingsSubPage.customAi) {
                                navRow(
                                    icon: "key.fill",
                                    iconColor: BotanicalTheme.signal,
                                    title: "自定义 AI 接口（自带 Key）",
                                    summary: customApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "未配置" : "已连接"
                                )
                            }
                            .buttonStyle(.plain)

                            Divider().opacity(0.42).padding(.vertical, 8)

                            NavigationLink(value: SettingsSubPage.relaxGuard) {
                                navRow(
                                    icon: "leaf.fill",
                                    iconColor: BotanicalTheme.primary,
                                    title: "小圆雀轻提醒与情绪灵敏度",
                                    summary: relaxReminderEnabled ? "开启中" : "已暂停"
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // 4. 数据与苹果生态
                    settingsGroupCard(title: "数据与苹果生态", icon: "icloud.and.arrow.up.fill") {
                        VStack(spacing: 0) {
                            NavigationLink(value: SettingsSubPage.backupSync) {
                                navRow(
                                    icon: "folder.badge.gearshape",
                                    iconColor: BotanicalTheme.primaryDark,
                                    title: "本地 JSON 备份与恢复",
                                    summary: "导出 / 还原"
                                )
                            }
                            .buttonStyle(.plain)

                            Divider().opacity(0.42).padding(.vertical, 8)

                            NavigationLink(value: SettingsSubPage.appleEco) {
                                navRow(
                                    icon: "applelogo",
                                    iconColor: BotanicalTheme.textPrimary,
                                    title: "Apple 提醒事项与日历足迹",
                                    summary: (proStore.isPro && (appState.twoWayRemindersSync || appState.autoCalendarFootprint)) ? "已开启" : "查看设置"
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
            }
            .liquidSheetCanvasBackground()
            .navigationTitle("设置")
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ui_snapshot_ready_settings")
            .navigationDestination(for: SettingsSubPage.self) { sub in
                subPageView(sub)
            }
            .onAppear {
                let cfg = AiApiConfig.load()
                customBaseUrl = cfg.baseURL
                customModel = cfg.model
                customApiKey = cfg.apiKey
                selectedHapticProfile = SensoryFeedbackService.shared.currentProfile
                SensoryFeedbackService.shared.chargeSoundEnabled = appState.soundEnabled
                relaxReminderEnabled = RelaxationGuardService.shared.isEnabled
                relaxAnnoyanceLevel = RelaxationGuardService.shared.annoyanceLevel

                if let target = initialSection, navPath.isEmpty {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                        switch target {
                        case .backupSync: navPath.append(SettingsSubPage.backupSync)
                        case .relaxCustom: navPath.append(SettingsSubPage.relaxGuard)
                        case .customAi: navPath.append(SettingsSubPage.customAi)
                        case .smartNow: navPath.append(SettingsSubPage.smartNow)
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

    // MARK: - 二级子页路由

    @ViewBuilder
    private func subPageView(_ page: SettingsSubPage) -> some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 16) {
                if let msg = feedbackMessage {
                    feedbackBanner(msg)
                }

                switch page {
                case .sensory:
                    appearanceModeCard
                    hapticSensoryCard
                case .posterAndSkin:
                    celebrationLayoutControlCard
                    themeSkinCard
                case .ratioAndAiPraise:
                    aiCelebrationToggleCard
                    CelebrationRatioControlCard(useLiquidGlass: true)
                    quoteSourceControlCard
                case .ritualsAndQuotes:
                    celebrationRitualCard
                    customAffirmationsCard
                case .customAi:
                    customAiConfigCard
                case .relaxGuard:
                    relaxGuardControlCard
                case .backupSync:
                    backupSyncCard
                case .appleEco:
                    appleEcoCard
                case .smartNow:
                    smartNowSettingsCard
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
        }
        .liquidSheetCanvasBackground()
        .navigationTitle(subPageTitle(page))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func subPageTitle(_ page: SettingsSubPage) -> String {
        switch page {
        case .sensory: return "触觉与感官体验"
        case .posterAndSkin: return "海报样式与画境皮肤"
        case .ratioAndAiPraise: return "内容配比与 AI 夸夸官"
        case .ritualsAndQuotes: return "微动作与专属语料"
        case .customAi: return "自定义 AI 接口"
        case .relaxGuard: return "小圆雀轻提醒"
        case .backupSync: return "本地 JSON 备份恢复"
        case .appleEco: return "苹果生态同步"
        case .smartNow: return "此刻 · 智能护盾"
        }
    }

    private func feedbackBanner(_ msg: String) -> some View {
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

    private func settingsGroupCard<Content: View>(
        title: String,
        icon: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle(title, icon: icon)
            content()
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 10)
    }

    private func navRow(icon: String, iconColor: Color, title: String, summary: String) -> some View {
        HStack(spacing: 11) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(iconColor)
                .frame(width: 32, height: 32)
                .background(iconColor.opacity(0.13))
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

            Text(title)
                .font(.system(size: 14.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textPrimary)
                .lineLimit(1)

            Spacer(minLength: 6)

            Text(summary)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineLimit(1)

            Image(systemName: "chevron.right")
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(BotanicalTheme.textHint)
        }
        .contentShape(Rectangle())
    }

    // MARK: - 独立功能卡片（完整继承原有 12+ 项能力 + AI 夸夸开关）

    private var aiCelebrationToggleCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("AI 专属夸夸官", icon: "lightbulb")

            Toggle(isOn: Binding(
                get: { appState.enableAiCelebrationPraise },
                set: { newVal in
                    SensoryFeedbackService.shared.lightTap()
                    appState.setEnableAiCelebrationPraise(newVal)
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("按需生成专属肯定（默认 0 Token）")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text(appState.isAiApiConfigured
                         ? "关闭时使用本地精选短句，也可在海报页点「AI 定制」单次生成"
                         : "尚未配置 AI Key，默认使用本地精选中文短句库")
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .tint(BotanicalTheme.primary)
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 24, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 12)
    }

    private var backupSyncCard: some View {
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
    }

    private var appleEcoCard: some View {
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
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            .disabled(isSyncingReminders)
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 24, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 12)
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

    // MARK: - Build 15 此刻 · 智能护盾设置子页

    private var smartNowSettingsCard: some View {
        let now = appState.smartNowAssessment
        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("此刻状态与自动护盾", icon: "leaf.fill")
                Text("只根据本机的使用节奏与你主动点的感受按钮推测状态，不调用 AI、不上传，也不做任何医学诊断。")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Image(systemName: now.mood.symbolName)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                    Text("当前推测：\(now.mood.title)")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Spacer(minLength: 0)
                }
                .padding(10)
                .background(BotanicalTheme.surfaceMuted.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                Toggle(isOn: Binding(
                    get: { appState.autoLowEnergyEnabled },
                    set: { newValue in
                        SensoryFeedbackService.shared.selection()
                        appState.setSmartAutoLowEnergyEnabled(newValue)
                    }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("检测到持续紧绷/疲劳时自动切低电量")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Text("你自己手动切回轻盈后，当天不再抢回")
                            .font(.system(size: 11.5))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }
                }
                .tint(BotanicalTheme.primary)

                Toggle(isOn: Binding(
                    get: { appState.smartNudgeEnabled },
                    set: { newValue in
                        SensoryFeedbackService.shared.selection()
                        appState.setSmartNudgeEnabled(newValue)
                    }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("允许温柔提醒（应用内 + 每日至多 1 条本地通知）")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Text("仅在高置信紧绷/低电量时轻轻提示，不催任务")
                            .font(.system(size: 11.5))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }
                }
                .tint(BotanicalTheme.primary)

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    let wasFusedOpen = appState.showFusedNowSheet
                    dismiss()
                    if !wasFusedOpen {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            appState.presentFusedNow(channel: .now)
                        }
                    }
                } label: {
                    Text("打开完整「此刻」面板")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.onPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            }
            .padding(16)
            .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 10)

            VStack(alignment: .leading, spacing: 9) {
                sectionTitle("自动护盾的触发规则", icon: "moon.fill")
                smartNowRuleRow("1", "来回切换页面：5 分钟内切换 ≥ 5 次")
                smartNowRuleRow("2", "反复想打卡又取消：15 分钟内取消 ≥ 3 次")
                smartNowRuleRow("3", "深夜还在翻：23:00–05:00 打开并仍在看清单")
                smartNowRuleRow("4", "你主动点了「有点累」")
                Text("只打开一次、只犹豫一两次不会触发；任何一项由你手动说「还好」都会大幅降低紧绷分。")
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.textHint)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.info, interactive: false, shadowRadius: 8)

            VStack(alignment: .leading, spacing: 9) {
                sectionTitle("记录与隐私", icon: "lock.fill")
                Text("当前本机共保存 \(appState.smartSignals.count) 条操作信号。信号只保存在本机偏好文件，不写入 JSON 备份，不上传云端。")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    appState.clearSmartSignals()
                } label: {
                    Text("清空本机节奏记录")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.danger)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(BotanicalTheme.danger.opacity(0.08))
                        .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                .disabled(appState.smartSignals.isEmpty)
                .opacity(appState.smartSignals.isEmpty ? 0.5 : 1.0)
            }
            .padding(16)
            .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.secondary, interactive: false, shadowRadius: 8)
        }
    }

    private func smartNowRuleRow(_ number: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(number)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .frame(width: 18, height: 18)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Circle())
            Text(text)
                .font(.system(size: 12.5))
                .foregroundColor(BotanicalTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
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

            Text("全站画卷、一封信、3D 生态球与庆祝卡均原生支持清晨森雾与深森月夜护眼双模。")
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

    private enum PosterSkinSwitchMode: String, CaseIterable, Identifiable {
        case random = "随机轮换"
        case fixed = "固定选择"
        var id: String { rawValue }
    }

    private var themeSkinCard: some View {
        let posterPresets: [(index: Int, name: String, imageName: String, badgeColor: Color)] = [
            (0, "晨光山丘", "CanopyCardMorningHills", Color(hex: 0x1B5E42)),
            (1, "深森月夜", "CanopyCardMoonlitPines", Color(hex: 0xC9A762)),
            (2, "暖杏花环", "CanopyCardApricotWreath", Color(hex: 0xC97B5A)),
            (3, "暖阳山谷", "CanopyCardSunlitValley", Color(hex: 0x1B6B66))
        ]
        let currentSwitchMode: PosterSkinSwitchMode = appState.isCelebrationRandomStyle ? .random : .fixed

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                sectionTitle("庆祝页面皮肤", icon: "paintpalette.fill")
                Spacer()
                Text(appState.isCelebrationRandomStyle ? "每次自动轮换" : "已固定样式")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(BotanicalTheme.textHint)
            }

            HStack(spacing: 4) {
                ForEach(PosterSkinSwitchMode.allCases) { mode in
                    let isSelected = currentSwitchMode == mode
                    Button {
                        SensoryFeedbackService.shared.selection()
                        withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                            appState.setCelebrationPosterMode(isRandom: mode == .random)
                        }
                    } label: {
                        Text(mode.rawValue)
                            .font(.system(size: 12.5, weight: isSelected ? .bold : .medium))
                            .foregroundColor(isSelected ? BotanicalTheme.textPrimary : BotanicalTheme.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(isSelected ? BotanicalTheme.surface : Color.clear)
                                    .shadow(color: isSelected ? Color.black.opacity(0.06) : Color.clear, radius: 3, y: 1)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(BotanicalTheme.surfaceMuted)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .zIndex(2)

            if appState.isCelebrationRandomStyle {
                Text("每次打卡将自动从「晨光山丘 / 深森月夜 / 暖杏花环 / 暖阳山谷」4 套莫兰迪卡面中抽取呈现，浅深色与全布局均忠实呈现所选画境。")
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
                                Color.clear
                                    .frame(height: 82)
                                    .overlay {
                                        Image(item.imageName)
                                            .resizable()
                                            .scaledToFill()
                                            .allowsHitTesting(false)
                                    }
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
                            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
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
        let displayedRituals: [String] = {
            if appState.celebrationRitualScene == .all {
                return appState.allCelebrationRituals
            }
            let sceneMatches = appState.celebrationRitualScene.presetRituals
            let custom = appState.customCelebrationRituals
            return sceneMatches + custom
        }()

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                sectionTitle("我的庆祝微动作", icon: "sun.max.fill")
                Spacer()
                Text(appState.isCelebrationRitualRandom ? "已启用 \(appState.enabledCelebrationRituals.count) 项" : "已固定招牌动作")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(BotanicalTheme.textHint)
            }

            Text("按住共振或火漆落印的 0.7 秒内同步做这个小动作，帮大脑记住此刻的轻松感；怕在外尴尬可切到「公开静默防社死」")
                .font(.system(size: 11.5))
                .foregroundColor(BotanicalTheme.textSecondary)

            ritualSceneSelectorRow

            if let rehearsal = appState.previewRitualText {
                ritualPreviewBanner(rehearsal)
            }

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
                ForEach(displayedRituals, id: \.self) { ritual in
                    ritualOptionRow(ritual: ritual)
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

    private var ritualSceneSelectorRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(CelebrationRitualScene.allCases) { scene in
                        let selected = appState.celebrationRitualScene == scene
                        let fg: Color = selected ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary
                        let bg: Color = selected ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted
                        Button {
                            SensoryFeedbackService.shared.selection()
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                appState.setCelebrationRitualScene(scene)
                            }
                        } label: {
                            Text(scene.title)
                                .font(.system(size: 11.5, weight: selected ? .bold : .medium))
                                .foregroundColor(fg)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(bg)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Text(appState.celebrationRitualScene.subtitle)
                .font(.system(size: 10.5))
                .foregroundColor(BotanicalTheme.textHint)
        }
    }

    private func ritualPreviewBanner(_ rehearsal: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "seal.fill")
                .font(.system(size: 13))
                .foregroundColor(BotanicalTheme.gold)
            VStack(alignment: .leading, spacing: 2) {
                Text("试演刚才那一秒")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                Text(rehearsal)
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textPrimary)
            }
            Spacer()
            Button {
                withAnimation(.easeOut(duration: 0.18)) {
                    appState.previewRitualText = nil
                }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 14))
                    .foregroundColor(BotanicalTheme.textHint)
            }
            .buttonStyle(.plain)
        }
        .padding(10)
        .background(BotanicalTheme.warmBg)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(BotanicalTheme.warmBorder, lineWidth: 0.8))
    }

    private func ritualOptionRow(ritual: String) -> some View {
        let isCustom = appState.customCelebrationRituals.contains(ritual)
        let isSelected = appState.isCelebrationRitualRandom
            ? appState.enabledCelebrationRituals.contains(ritual)
            : (appState.fixedCelebrationRitual == ritual)
        let rowBg: Color = isSelected ? BotanicalTheme.primarySoft.opacity(0.45) : BotanicalTheme.surfaceMuted.opacity(0.75)

        return HStack(spacing: 8) {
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

            Button {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                    appState.previewCelebrationRitual(ritual)
                }
            } label: {
                Text("试演")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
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
        .background(rowBg)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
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
                        return "点击主按钮即刻绽放全屏烟花，庆祝微动作柔和浮升。"
                    case .classicFirework:
                        return "点击主按钮 0 延迟绽放多波次全屏烟花与垂落金粉。"
                    case .waxStamp:
                        return "极简手帐排版，点击主按钮即刻落印并绽放全屏烟花。"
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
                    ? "精选纯中文短句库（0 延迟、64 条去重）"
                    : "本地精选库为主，联网按 20% 补充诗词与笑话"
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

            Text("提示词全内置在本地，升级微步 Pro 后填入个人 API Key 即可使用愿望拆解、AI 专属夸夸与小圆雀深度倾诉；仅保存在本地设备。")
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
                ForEach(fetchedModels, id: \.self) { model in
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
