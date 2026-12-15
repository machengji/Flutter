import SwiftUI

/// 全站统一的高定手帐点击完成框形状
enum ArtisanCheckShape: Equatable {
    /// 苹果超椭圆圆角方框（用于一次性愿望与子步骤）
    case squircle(cornerRadius: CGFloat)
    /// 纯净单圆环（用于每日滋养习惯，告别双圈套娃与圆心靶心点）
    case circle
}

/// 语义色调（遵循高定莫兰迪克制体系）
enum ArtisanCheckTone: Equatable {
    /// 清晨青苔玉（普通愿望 / 习惯）
    case emerald
    /// 暖陶琥珀釉（主要矛盾愿望）
    case terracotta
    /// 香槟暖金（基石 / 核心习惯）
    case warmGold
}

/// 勾选状态
enum ArtisanCheckState: Equatable {
    case unchecked
    case checked
    case cycleDone
    case resting
    case archived
    case paused
}

/// 手绘一笔画折线勾形（支持 `.trim(from: 0, to: checkTrim)` 丝滑描出）
struct AnimatedCheckmarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: w * 0.24, y: h * 0.52))
        path.addLine(to: CGPoint(x: w * 0.43, y: h * 0.70))
        path.addLine(to: CGPoint(x: w * 0.76, y: h * 0.32))
        return path
    }
}

/// 全站同源高定手帐点击完成框（愿望主卡 22pt 超椭圆方框 / 子步骤 18pt 方框 / 习惯 23pt 纯净圆环）
struct ArtisanCheckControl: View {
    let shape: ArtisanCheckShape
    let size: CGFloat
    let state: ArtisanCheckState
    var tone: ArtisanCheckTone = .emerald
    var hitSize: CGFloat = 44
    var showsTapRipple: Bool = true
    var guardAgainstScrollTap: Bool = true
    let accessibilityLabel: String
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var checkTrim: CGFloat
    @State private var showRipple: Bool = false
    @State private var rippleProgress: CGFloat = 0

    init(
        shape: ArtisanCheckShape,
        size: CGFloat,
        state: ArtisanCheckState,
        tone: ArtisanCheckTone = .emerald,
        hitSize: CGFloat = 44,
        showsTapRipple: Bool = true,
        guardAgainstScrollTap: Bool = true,
        accessibilityLabel: String,
        action: @escaping () -> Void
    ) {
        self.shape = shape
        self.size = size
        self.state = state
        self.tone = tone
        self.hitSize = hitSize
        self.showsTapRipple = showsTapRipple
        self.guardAgainstScrollTap = guardAgainstScrollTap
        self.accessibilityLabel = accessibilityLabel
        self.action = action
        self._checkTrim = State(initialValue: state == .checked ? 1.0 : 0.0)
    }

    private var isDark: Bool { colorScheme == .dark }
    private var isChecked: Bool { state == .checked }
    private var isDisabled: Bool { state == .paused }
    private var isStatic: Bool { reduceMotion || UISnapshotLaunchConfig.isEnabled }

    var body: some View {
        Button {
            guard !isDisabled else { return }
            if guardAgainstScrollTap && ScrollActivityGuard.shared.isActivelyScrolling {
                return
            }
            if showsTapRipple && state == .unchecked && !isStatic {
                showRipple = true
                rippleProgress = 0
                withAnimation(.easeOut(duration: 0.40)) {
                    rippleProgress = 1.0
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) {
                    showRipple = false
                }
            }
            action()
        } label: {
            ZStack {
                if showRipple {
                    shapeStrokeOverlay(
                        color: checkedPrimaryColor.opacity(Double(1.0 - rippleProgress) * 0.56),
                        lineWidth: 1.8
                    )
                    .frame(width: size + rippleProgress * 16, height: size + rippleProgress * 16)
                    .allowsHitTesting(false)
                }

                controlSurface
                    .frame(width: size, height: size)

                if isChecked {
                    AnimatedCheckmarkShape()
                        .trim(from: 0, to: checkTrim)
                        .stroke(
                            Color(hex: 0xFFFDF8),
                            style: StrokeStyle(
                                lineWidth: max(1.8, size * 0.105),
                                lineCap: .round,
                                lineJoin: .round
                            )
                        )
                        .frame(width: size, height: size)
                        .allowsHitTesting(false)
                } else if state == .cycleDone {
                    Image(systemName: "checkmark")
                        .font(.system(size: max(10, size * 0.48), weight: .semibold))
                        .foregroundColor(checkedPrimaryColor.opacity(0.88))
                } else if state == .resting {
                    Image(systemName: "moon.zzz")
                        .font(.system(size: max(10, size * 0.44), weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary.opacity(0.82))
                } else if state == .archived {
                    Image(systemName: "archivebox")
                        .font(.system(size: max(10, size * 0.46), weight: .semibold))
                        .foregroundColor(BotanicalTheme.textHint)
                } else if state == .paused {
                    Image(systemName: "pause")
                        .font(.system(size: max(10, size * 0.46), weight: .semibold))
                        .foregroundColor(BotanicalTheme.textHint)
                }
            }
            .frame(width: hitSize, height: hitSize)
            .contentShape(Circle())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.88))
        .disabled(isDisabled)
        .accessibilityLabel(accessibilityLabel)
        .onChange(of: state) { newState in
            if newState == .checked {
                if isStatic {
                    checkTrim = 1.0
                } else {
                    checkTrim = 0.0
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                        checkTrim = 1.0
                    }
                }
            } else {
                checkTrim = 0.0
            }
        }
    }

    // MARK: - 表面质感（未完成微凹手帐槽 / 已完成温润釉面 / 静音归档暂停态）

    @ViewBuilder
    private var controlSurface: some View {
        switch shape {
        case .squircle(let cornerRadius):
            let rounded = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            if isChecked {
                rounded
                    .fill(checkedGlazeGradient)
                    .overlay {
                        rounded.fill(topGlazeSheen)
                    }
                    .overlay {
                        rounded.strokeBorder(Color.white.opacity(isDark ? 0.16 : 0.24), lineWidth: 0.7)
                    }
            } else if state == .cycleDone {
                rounded
                    .fill(checkedPrimaryColor.opacity(isDark ? 0.16 : 0.10))
                    .overlay {
                        rounded.strokeBorder(checkedPrimaryColor.opacity(isDark ? 0.56 : 0.42), lineWidth: 1.4)
                    }
            } else if state == .resting {
                rounded
                    .fill(BotanicalTheme.surfaceMuted.opacity(isDark ? 0.85 : 0.92))
                    .overlay {
                        rounded.strokeBorder(BotanicalTheme.textHint.opacity(0.32), lineWidth: 1.2)
                    }
            } else if state == .archived || state == .paused {
                rounded
                    .fill(BotanicalTheme.surfaceMuted.opacity(0.85))
                    .overlay {
                        rounded.strokeBorder(BotanicalTheme.textHint.opacity(0.28), lineWidth: 1.2)
                    }
            } else {
                // 未完成态：纯净宣纸/夜玉微凹方框（无中心圆点、无外层套娃）
                rounded
                    .fill(uncheckedPaperFill)
                    .overlay {
                        // 极轻顶部微凹阴影
                        rounded
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.black.opacity(isDark ? 0.22 : 0.07),
                                        Color.clear
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 1.2
                            )
                            .padding(0.8)
                    }
                    .overlay {
                        rounded.strokeBorder(uncheckedBorderColor, lineWidth: 1.6)
                    }
            }

        case .circle:
            if isChecked {
                Circle()
                    .fill(checkedGlazeGradient)
                    .overlay {
                        Circle().fill(topGlazeSheen)
                    }
                    .overlay {
                        Circle().strokeBorder(Color.white.opacity(isDark ? 0.16 : 0.24), lineWidth: 0.7)
                    }
            } else if state == .cycleDone {
                Circle()
                    .fill(checkedPrimaryColor.opacity(isDark ? 0.16 : 0.10))
                    .overlay {
                        Circle().strokeBorder(checkedPrimaryColor.opacity(isDark ? 0.56 : 0.42), lineWidth: 1.45)
                    }
            } else if state == .resting {
                Circle()
                    .fill(BotanicalTheme.surfaceMuted.opacity(isDark ? 0.85 : 0.92))
                    .overlay {
                        Circle().strokeBorder(BotanicalTheme.textHint.opacity(0.32), lineWidth: 1.25)
                    }
            } else if state == .archived || state == .paused {
                Circle()
                    .fill(BotanicalTheme.textHint.opacity(0.10))
                    .overlay {
                        Circle().strokeBorder(BotanicalTheme.textHint.opacity(0.28), lineWidth: 1.3)
                    }
            } else {
                // 未完成态：纯净单圆环（彻底告别双圈套娃与中心圆点）
                Circle()
                    .fill(uncheckedCircleFill)
                    .overlay {
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.black.opacity(isDark ? 0.20 : 0.06),
                                        Color.clear
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 1.1
                            )
                            .padding(0.8)
                    }
                    .overlay {
                        Circle().strokeBorder(uncheckedBorderColor, lineWidth: 1.65)
                    }
            }
        }
    }

    @ViewBuilder
    private func shapeStrokeOverlay(color: Color, lineWidth: CGFloat) -> some View {
        switch shape {
        case .squircle(let cornerRadius):
            RoundedRectangle(cornerRadius: cornerRadius + 3.5, style: .continuous)
                .stroke(color, lineWidth: lineWidth)
        case .circle:
            Circle()
                .stroke(color, lineWidth: lineWidth)
        }
    }

    private var checkedPrimaryColor: Color {
        switch tone {
        case .emerald:
            return Color(hex: 0x2F7A59)
        case .terracotta:
            return Color(hex: 0xB96E4D)
        case .warmGold:
            return Color(hex: 0xC69A4B)
        }
    }

    private var checkedGlazeGradient: LinearGradient {
        switch tone {
        case .emerald:
            return LinearGradient(
                colors: [Color(hex: 0x2F7A59), Color(hex: 0x1E5A3F)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .terracotta:
            return LinearGradient(
                colors: [Color(hex: 0xC07352), Color(hex: 0x9B5236)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .warmGold:
            return LinearGradient(
                colors: [Color(hex: 0xCCA052), Color(hex: 0xA77B34)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var topGlazeSheen: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: Color.white.opacity(0.28), location: 0.0),
                .init(color: Color.clear, location: 0.56)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var uncheckedPaperFill: Color {
        if tone == .terracotta {
            return isDark ? Color(hex: 0x211A16).opacity(0.90) : Color(hex: 0xFFFBF7)
        }
        return isDark ? Color(hex: 0x13221B).opacity(0.88) : Color(hex: 0xFDFBF7)
    }

    private var uncheckedCircleFill: Color {
        if tone == .warmGold {
            return isDark ? Color(hex: 0x241E14).opacity(0.90) : Color(hex: 0xD6A64F).opacity(0.08)
        }
        return isDark ? Color(hex: 0x13221B).opacity(0.88) : Color(hex: 0xFDFBF7)
    }

    private var uncheckedBorderColor: Color {
        switch tone {
        case .emerald:
            return BotanicalTheme.primary.opacity(isDark ? 0.64 : 0.52)
        case .terracotta:
            return Color(hex: 0xB96E4D).opacity(isDark ? 0.84 : 0.78)
        case .warmGold:
            return Color(hex: 0xC69A4B).opacity(isDark ? 0.82 : 0.74)
        }
    }
}
