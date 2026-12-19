import SwiftUI

enum NowBreathBarStyle: Equatable {
    case heroDeck
    case compactDeck
}

/// 核心引流叠纸手账卡片「顺手做 · 整理」：
/// - 愿望首页以 `.heroDeck` 叠纸牌叠英雄位呈现，营造“没事点开翻一张顺手小事”的低阻抗吸引力
/// - 习惯页自动或显式以 `.compactDeck` 紧凑同源叠卡呈现，保持轻盈克制
/// - 分钟级感知时段与当前页上下文，真实透明呈现推荐理由（无信号仅展示「顺手做」，严格零兜底）
struct NowDeclutterBreathBar: View {
    let declutterScope: DeclutterScope
    var style: NowBreathBarStyle? = nil

    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }

    private var resolvedStyle: NowBreathBarStyle {
        style ?? (declutterScope == .plans ? .heroDeck : .compactDeck)
    }

    private var accentColor: Color {
        switch appState.smartNowAssessment.mood {
        case .calm: return BotanicalTheme.primary
        case .tense, .overloaded: return BotanicalTheme.warmInk
        case .sad: return Color(hex: isDark ? 0x89B6D6 : 0x3D6A8A)
        case .tired: return BotanicalTheme.info
        }
    }

    private func headerCaption(for action: SmartNextAction) -> String {
        if let badge = action.reasonBadge?.trimmingCharacters(in: .whitespacesAndNewlines), !badge.isEmpty {
            return "顺手做 · \(badge)"
        }
        return "顺手做"
    }

    private func primaryTitle(for action: SmartNextAction) -> String {
        if action.kind != .breathe,
           let step = action.tinyStep?.trimmingCharacters(in: .whitespacesAndNewlines),
           !step.isEmpty,
           step != action.title {
            return step
        }
        return action.title
    }

    private func subtitleLine(for action: SmartNextAction) -> String? {
        if action.kind == .breathe {
            let clean = action.contextLine.trimmingCharacters(in: .whitespacesAndNewlines)
            return clean.isEmpty ? nil : clean
        }
        if let step = action.tinyStep?.trimmingCharacters(in: .whitespacesAndNewlines),
           !step.isEmpty,
           step != action.title {
            return action.title
        }
        let cleanContext = action.contextLine.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleanContext.isEmpty ? nil : cleanContext
    }

    private func compactPreviewTitle(for action: SmartNextAction) -> String {
        if action.kind == .breathe {
            return action.title
        }
        let primary = primaryTitle(for: action)
        if let sub = subtitleLine(for: action) {
            return "\(primary) · \(sub)"
        }
        return primary
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let action = appState.smartBreathBarAction(for: declutterScope, now: context.date)
            Group {
                switch resolvedStyle {
                case .heroDeck:
                    heroDeckView(for: action)
                case .compactDeck:
                    compactDeckView(for: action)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("now_declutter_breath_bar")
        }
    }

    // MARK: - 愿望首页「叠纸手账牌叠」英雄卡（.heroDeck）

    private func heroDeckView(for action: SmartNextAction) -> some View {
        ZStack(alignment: .bottom) {
            // 底层实体叠纸露边（视觉暗示内部有一叠可随时翻开的顺手小卡）
            RoundedRectangle(cornerRadius: 19, style: .continuous)
                .fill(
                    isDark
                        ? Color(hex: 0x1A3428).opacity(0.62)
                        : Color(hex: 0xDFECE2).opacity(0.90)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 19, style: .continuous)
                        .stroke(accentColor.opacity(isDark ? 0.24 : 0.18), lineWidth: 0.75)
                )
                .frame(height: 28)
                .padding(.horizontal, 14)
                .offset(y: 5)
                .allowsHitTesting(false)

            // 主英雄卡面
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Button {
                        openNowStage(for: action)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "rectangle.stack.fill")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(accentColor)

                            Text(headerCaption(for: action))
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(accentColor)
                                .lineLimit(1)
                                .minimumScaleFactor(0.86)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(accentColor.opacity(isDark ? 0.16 : 0.10))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 4)

                    subtleDeclutterButton
                }

                Button {
                    openNowStage(for: action)
                } label: {
                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(primaryTitle(for: action))
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(BotanicalTheme.textPrimary)
                                .lineLimit(1)

                            if let sub = subtitleLine(for: action) {
                                Text(sub)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                                    .lineLimit(1)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        HStack(spacing: 3.5) {
                            Text(action.kind == .breathe ? "缓一下" : "翻开")
                                .font(.system(size: 12.5, weight: .bold))
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundColor(BotanicalTheme.onPrimary)
                        .padding(.horizontal, 13)
                        .frame(height: 34)
                        .background(
                            LinearGradient(
                                colors: [BotanicalTheme.primaryLight, BotanicalTheme.primary],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .clipShape(Capsule())
                        .shadow(color: BotanicalTheme.primary.opacity(isDark ? 0.28 : 0.22), radius: 6, y: 2)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
                .accessibilityLabel("打开顺手做，翻看并专注这一件小事")
                .accessibilityIdentifier("smart_now_open_button")
            }
            .padding(.horizontal, 14)
            .padding(.top, 11)
            .padding(.bottom, 13)
            .background {
                ZStack {
                    LinearGradient(
                        colors: isDark
                            ? [Color(hex: 0x162D23), Color(hex: 0x102019)]
                            : [Color(hex: 0xFFFFFF), Color(hex: 0xEAF3EC)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    RadialGradient(
                        colors: [
                            accentColor.opacity(isDark ? 0.16 : 0.10),
                            Color.clear
                        ],
                        center: .topLeading,
                        startRadius: 4,
                        endRadius: 190
                    )
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 21, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 21, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [
                                accentColor.opacity(isDark ? 0.42 : 0.30),
                                BotanicalTheme.border.opacity(isDark ? 0.65 : 0.55)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.0
                    )
            )
            .shadow(color: BotanicalTheme.shadowLight, radius: 10, y: 4)
        }
        .padding(.bottom, 5)
    }

    // MARK: - 习惯页同源紧凑叠卡条（.compactDeck）

    private func compactDeckView(for action: SmartNextAction) -> some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    isDark
                        ? Color(hex: 0x193025).opacity(0.55)
                        : Color(hex: 0xE2EEE5).opacity(0.85)
                )
                .frame(height: 20)
                .padding(.horizontal, 14)
                .offset(y: 4)
                .allowsHitTesting(false)

            HStack(spacing: 10) {
                Button {
                    openNowStage(for: action)
                } label: {
                    HStack(spacing: 9) {
                        Image(systemName: "rectangle.stack.fill")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(accentColor)
                            .frame(width: 30, height: 30)
                            .background(accentColor.opacity(isDark ? 0.18 : 0.12))
                            .clipShape(Circle())

                        VStack(alignment: .leading, spacing: 2) {
                            Text(headerCaption(for: action))
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(accentColor)
                                .lineLimit(1)
                            Text(compactPreviewTitle(for: action))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(BotanicalTheme.textPrimary)
                                .lineLimit(1)
                        }

                        Spacer(minLength: 2)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(BotanicalTheme.textHint)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
                .accessibilityLabel("打开顺手做，专注做这一件")
                .accessibilityIdentifier("smart_now_open_button")

                subtleDeclutterButton
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                LinearGradient(
                    colors: isDark
                        ? [Color(hex: 0x152A21), Color(hex: 0x11201A)]
                        : [Color(hex: 0xFFFFFF), Color(hex: 0xEEF5EF)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(accentColor.opacity(isDark ? 0.28 : 0.20), lineWidth: 0.9)
            )
        }
        .padding(.bottom, 4)
    }

    private var subtleDeclutterButton: some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            appState.presentFusedNow(channel: .declutter, declutterScope: declutterScope)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 11, weight: .semibold))
                Text("整理")
                    .font(.system(size: 11.5, weight: .semibold))
            }
            .foregroundColor(BotanicalTheme.textSecondary)
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(BotanicalTheme.surface.opacity(isDark ? 0.44 : 0.78))
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(BotanicalTheme.border.opacity(0.8), lineWidth: 0.7)
            )
            .frame(minHeight: 34)
            .contentShape(Rectangle())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityLabel("打开整理")
    }

    private func openNowStage(for action: SmartNextAction) {
        SensoryFeedbackService.shared.lightTap()
        appState.presentFusedNow(
            channel: .now,
            declutterScope: declutterScope,
            initialPinnedActionId: action.kind == .breathe ? nil : action.id
        )
    }
}
