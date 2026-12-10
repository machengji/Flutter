import SwiftUI

/// 完成微步后，一枚柔和翠绿/暖金露珠沿二次贝塞尔弧线轻盈飞向顶部成长树徽章（零星芒，严格遵循 Reduce Motion）
struct DewdropSeedFlightOverlay: View {
    let flightSignal: Int
    var startPoint: CGPoint? = nil
    var targetPoint: CGPoint? = nil
    var useWarmTone: Bool = false
    var onArrived: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flightStart: Date? = nil
    @State private var activeToken: Int = 0

    private let duration: TimeInterval = 0.56

    var body: some View {
        GeometryReader { geo in
            let fallbackStart = CGPoint(x: geo.size.width * 0.50, y: geo.size.height * 0.54)
            let fallbackTarget = CGPoint(x: geo.size.width - 42, y: 74)
            let p0 = startPoint ?? fallbackStart
            let p2 = targetPoint ?? fallbackTarget

            if let start = flightStart, !reduceMotion {
                TimelineView(.animation) { timeline in
                    let elapsed = timeline.date.timeIntervalSince(start)
                    let rawT = min(1.0, max(0.0, elapsed / duration))
                    if rawT < 1.0 {
                        Canvas { ctx, _ in
                            let eased = 1.0 - pow(1.0 - rawT, 3.0)
                            let midX = (p0.x + p2.x) * 0.5 + (p2.x > p0.x ? -18.0 : 18.0)
                            let ctrlY = min(p0.y, p2.y) - 64.0
                            let coreColor = useWarmTone ? Color(hex: 0xF0C25C) : Color(hex: 0x3B8D6A)
                            let glowColor = useWarmTone ? Color(hex: 0xF0C25C).opacity(0.42) : Color(hex: 0x6ECC9E).opacity(0.38)

                            // 起点扩散水波涟漪
                            let rippleP = min(1.0, rawT / 0.75)
                            let rippleR = 6.0 + rippleP * 22.0
                            let rippleAlpha = max(0.0, (1.0 - rippleP) * 0.62)
                            if rippleAlpha > 0.02 {
                                let rect = CGRect(x: p0.x - rippleR, y: p0.y - rippleR, width: rippleR * 2, height: rippleR * 2)
                                ctx.stroke(Path(ellipseIn: rect), with: .color(coreColor.opacity(rippleAlpha)), lineWidth: 1.6)
                            }

                            func bezierPoint(_ t: Double) -> CGPoint {
                                let inv = 1.0 - t
                                let x = inv * inv * p0.x + 2 * inv * t * midX + t * t * p2.x
                                let y = inv * inv * p0.y + 2 * inv * t * ctrlY + t * t * p2.y
                                return CGPoint(x: x, y: y)
                            }

                            // 5 枚渐变拖尾柔光滴
                            for k in 1...5 {
                                let trailT = max(0.0, eased - Double(k) * 0.042)
                                let pt = bezierPoint(trailT)
                                let r = max(1.5, 4.4 - Double(k) * 0.65)
                                let alpha = max(0.08, 0.56 - Double(k) * 0.11)
                                let rect = CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)
                                ctx.fill(Path(ellipseIn: rect), with: .color(coreColor.opacity(alpha)))
                            }

                            // 头部柔和露珠光籽
                            let head = bezierPoint(eased)
                            let glowRect = CGRect(x: head.x - 9.5, y: head.y - 9.5, width: 19, height: 19)
                            ctx.fill(Path(ellipseIn: glowRect), with: .color(glowColor))
                            let coreRect = CGRect(x: head.x - 4.8, y: head.y - 4.8, width: 9.6, height: 9.6)
                            ctx.fill(Path(ellipseIn: coreRect), with: .color(Color(hex: 0xFFFDF5)))
                            ctx.stroke(Path(ellipseIn: coreRect), with: .color(coreColor), lineWidth: 1.8)
                        }
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .onChange(of: flightSignal) { newValue in
            guard newValue > 0 else { return }
            activeToken = newValue
            if reduceMotion {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                    if activeToken == newValue {
                        onArrived?()
                    }
                }
                return
            }
            flightStart = Date()
            DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
                if activeToken == newValue {
                    flightStart = nil
                    onArrived?()
                }
            }
        }
    }
}
