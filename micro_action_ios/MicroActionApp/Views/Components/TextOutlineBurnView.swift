import SwiftUI
import UIKit
import CoreText

/// 基于 CoreText 实时提取中英文真实字形矢量轮廓，并按逐字顺序沿笔画边缘点燃燃烧的导火索金焰视图
struct TextOutlineBurnView: View {
    let text: String
    let fontSize: CGFloat
    let maxWidth: CGFloat
    let idleColor: Color
    let litColor: Color
    let isCharging: Bool
    let progress: Double
    let chargeTime: Double

    /// 预计算并缓存的多行文字矢量轮廓与弧长采样表（避免每帧重复调用 CoreText）
    private struct OutlineGeometry: Equatable {
        let text: String
        let widthBucket: Int
        let boundingSize: CGSize
        let combinedPath: Path
        let samples: [CGPoint]
        let cumLengths: [CGFloat]
        let totalLength: CGFloat

        static func == (lhs: OutlineGeometry, rhs: OutlineGeometry) -> Bool {
            lhs.text == rhs.text && lhs.widthBucket == rhs.widthBucket
        }

        func pointAndTangent(at fraction: Double) -> (point: CGPoint, tangent: CGVector)? {
            guard !samples.isEmpty, totalLength > 0.001 else { return nil }
            let clamped = max(0.0, min(1.0, fraction))
            let targetDist = CGFloat(clamped) * totalLength

            // 二分查找对应弧长区间
            var lo = 0
            var hi = cumLengths.count - 1
            while lo < hi {
                let mid = (lo + hi) / 2
                if cumLengths[mid] < targetDist {
                    lo = mid + 1
                } else {
                    hi = mid
                }
            }
            let idx = max(1, min(lo, samples.count - 1))
            let prevIdx = idx - 1
            let d0 = cumLengths[prevIdx]
            let d1 = cumLengths[idx]
            let segLen = max(0.0001, d1 - d0)
            let t = max(0.0, min(1.0, (targetDist - d0) / segLen))

            let p0 = samples[prevIdx]
            let p1 = samples[idx]
            let pt = CGPoint(
                x: p0.x + (p1.x - p0.x) * t,
                y: p0.y + (p1.y - p0.y) * t
            )
            let dx = p1.x - p0.x
            let dy = p1.y - p0.y
            let len = max(0.0001, hypot(dx, dy))
            return (pt, CGVector(dx: dx / len, dy: dy / len))
        }
    }

    @State private var cachedGeometry: OutlineGeometry? = nil

    var body: some View {
        let geo = cachedGeometry ?? Self.buildGeometry(text: text, fontSize: fontSize, maxWidth: maxWidth)
        let p = max(0.0, min(1.0, progress))

        // 与按住马达震动频率同步的高频跳动脉冲 (16Hz -> 42Hz)
        let pulseFreq = 16.0 + p * 26.0
        let flicker = isCharging ? (0.5 + 0.5 * sin(chargeTime * pulseFreq * Double.pi * 2.0)) : 0.0

        ZStack {
            // 1. 原始文字实心字形（大小严格固定 1.0 不放大，随燃烧微微泛起暖金余温）
            geo.combinedPath
                .fill(idleColor)
                .overlay {
                    if isCharging && p > 0.005 {
                        geo.combinedPath
                            .fill(litColor.opacity(0.28 + 0.48 * p))
                    }
                }

            if isCharging && p > 0.004 {
                // 2. 已烧过的文字边缘：留下一道炽热的暖金琥珀余烬描边
                geo.combinedPath
                    .trimmedPath(from: 0, to: CGFloat(p))
                    .stroke(
                        Color(hex: 0xF59E0B).opacity(0.72 + 0.25 * flicker),
                        style: StrokeStyle(lineWidth: 1.55, lineCap: .round, lineJoin: .round)
                    )
                    .shadow(color: Color(hex: 0xF97316).opacity(0.65), radius: 3.5)

                // 3. 紧随燃点后方的剧烈燃烧火舌段（炽亮金橙 + 炽白内核）
                let tailStart = max(0.0, p - 0.055)
                geo.combinedPath
                    .trimmedPath(from: CGFloat(tailStart), to: CGFloat(p))
                    .stroke(
                        Color(hex: 0xFFE38F),
                        style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round)
                    )
                    .shadow(color: Color(hex: 0xF59E0B).opacity(0.95), radius: 5.5)

                geo.combinedPath
                    .trimmedPath(from: CGFloat(max(0.0, p - 0.024)), to: CGFloat(p))
                    .stroke(
                        Color(hex: 0xFFFDF7),
                        style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round)
                    )

                // 4. 燃点炽白火芯 + 实时喷溅烟花火星与余烬（严格锁定在当前燃烧笔画边缘坐标）
                if let head = geo.pointAndTangent(at: p) {
                    burnSparkCanvas(
                        geo: geo,
                        headPoint: head.point,
                        tangent: head.tangent,
                        progress: p,
                        chargeTime: chargeTime,
                        flicker: flicker
                    )
                }
            }
        }
        .frame(width: geo.boundingSize.width, height: geo.boundingSize.height)
        .onAppear {
            refreshGeometryIfNeeded()
        }
        .onChange(of: text) { _ in
            refreshGeometryIfNeeded()
        }
        .onChange(of: Int(maxWidth)) { _ in
            refreshGeometryIfNeeded()
        }
    }

    private func refreshGeometryIfNeeded() {
        let bucket = max(40, Int(maxWidth))
        if cachedGeometry?.text != text || cachedGeometry?.widthBucket != bucket {
            cachedGeometry = Self.buildGeometry(text: text, fontSize: fontSize, maxWidth: maxWidth)
        }
    }

    /// 燃点炽白火芯 + 导火索金焰喷溅火星 + 已燃边缘细碎坠落余烬
    private func burnSparkCanvas(
        geo: OutlineGeometry,
        headPoint: CGPoint,
        tangent: CGVector,
        progress: Double,
        chargeTime: Double,
        flicker: Double
    ) -> some View {
        let sparkPalette: [Color] = [
            Color(hex: 0xFFFFFF),
            Color(hex: 0xFFF7D6),
            Color(hex: 0xFFE07D),
            Color(hex: 0xFDBA3C),
            Color(hex: 0xF97316)
        ]

        let pad: CGFloat = 80.0
        return Canvas { context, _ in
            let head = CGPoint(x: headPoint.x + pad, y: headPoint.y + pad)
            // A. 燃点外层暖橙琥珀光晕（随马达同频跳动）
            let outerR = CGFloat(13.0 + 7.0 * flicker + 4.0 * progress)
            let outerRect = CGRect(x: head.x - outerR, y: head.y - outerR, width: outerR * 2, height: outerR * 2)
            context.fill(
                Path(ellipseIn: outerRect),
                with: .radialGradient(
                    Gradient(colors: [
                        Color(hex: 0xFFFFFF).opacity(0.95),
                        Color(hex: 0xFFE38F).opacity(0.82),
                        Color(hex: 0xF97316).opacity(0.42),
                        Color.clear
                    ]),
                    center: head,
                    startRadius: 0.5,
                    endRadius: outerR
                )
            )

            // B. 燃点炽白核心火球
            let coreR = CGFloat(2.8 + 1.6 * flicker)
            let coreRect = CGRect(x: head.x - coreR, y: head.y - coreR, width: coreR * 2, height: coreR * 2)
            context.fill(Path(ellipseIn: coreRect), with: .color(.white))

            // C. 从燃点实时向四周喷溅并受重力下坠的 30 颗导火索金焰火星
            let sparkCount = 30
            let rate = 2.1 + progress * 2.4
            let baseAngle = atan2(Double(-tangent.dy), Double(-tangent.dx))

            for i in 0..<sparkCount {
                let h1 = Double((i * 7919 + 104729) % 1000) / 1000.0
                let h2 = Double((i * 3571 + 4219) % 1000) / 1000.0
                let h3 = Double((i * 6133 + 1811) % 1000) / 1000.0

                let life = (chargeTime * rate * (0.68 + 0.64 * h1) + h2).truncatingRemainder(dividingBy: 1.0)
                // 60% 火星沿燃点反切线锥形喷射，40% 360° 四散飞溅
                let angle: Double = (i % 5 < 3)
                    ? (baseAngle + (h3 - 0.5) * 2.1)
                    : (h3 * Double.pi * 2.0)
                let speed = 26.0 + h1 * (44.0 + 36.0 * progress)
                let vx = CGFloat(cos(angle) * speed)
                let vy = CGFloat(sin(angle) * speed - 12.0)
                let gravity: CGFloat = 135.0

                let px = head.x + vx * CGFloat(life)
                let py = head.y + vy * CGFloat(life) + gravity * CGFloat(life * life)

                let alpha = max(0.0, min(1.0, (1.0 - life) * (life < 0.08 ? life / 0.08 : 1.0)))
                let radius = CGFloat((1.1 + 1.9 * h2) * (1.0 - life * 0.62))
                let color = sparkPalette[i % sparkPalette.count].opacity(alpha)

                // 火星拉丝尾迹
                let tailDt: CGFloat = 0.042
                let tailX = px - vx * tailDt
                let tailY = py - (vy + 2.0 * gravity * CGFloat(life)) * tailDt
                var streak = Path()
                streak.move(to: CGPoint(x: tailX, y: tailY))
                streak.addLine(to: CGPoint(x: px, y: py))
                context.stroke(streak, with: .color(color.opacity(0.75)), lineWidth: max(0.75, radius * 0.72))

                let dot = Path(ellipseIn: CGRect(x: px - radius, y: py - radius, width: radius * 2, height: radius * 2))
                context.fill(dot, with: .color(color))
            }

            // D. 已燃笔画边缘零星掉落的 10 颗细碎余烬微粒
            let emberCount = 10
            for j in 0..<emberCount {
                let eh1 = Double((j * 4219 + 7919) % 1000) / 1000.0
                let eh2 = Double((j * 1811 + 6133) % 1000) / 1000.0
                let sampleFrac = max(0.0, progress - eh1 * min(progress, 0.35))
                guard let emberOrigin = geo.pointAndTangent(at: sampleFrac)?.point else { continue }

                let eLife = (chargeTime * (1.1 + 0.9 * eh2) + eh1).truncatingRemainder(dividingBy: 1.0)
                let ex = emberOrigin.x + pad + CGFloat(sin(eLife * 6.0 + eh2 * 10.0) * 4.5)
                let ey = emberOrigin.y + pad + CGFloat(eLife * eLife * 46.0)
                let eAlpha = sin(eLife * .pi) * 0.75 * progress
                let er = CGFloat((0.9 + 1.1 * eh1) * (1.0 - eLife * 0.45))
                let eDot = Path(ellipseIn: CGRect(x: ex - er, y: ey - er, width: er * 2, height: er * 2))
                context.fill(eDot, with: .color(Color(hex: 0xFDBA3C).opacity(eAlpha)))
            }
        }
        .frame(width: geo.boundingSize.width + pad * 2, height: geo.boundingSize.height + pad * 2)
        .allowsHitTesting(false)
    }

    // MARK: - CoreText 真实字形矢量轮廓提取与弧长采样

    private static func buildGeometry(text: String, fontSize: CGFloat, maxWidth: CGFloat) -> OutlineGeometry {
        let safeWidth = max(60, maxWidth)
        let widthBucket = Int(safeWidth)
        let font = UIFont.systemFont(ofSize: fontSize, weight: .bold)

        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byWordWrapping
        paragraph.lineSpacing = 4

        let attr = NSAttributedString(
            string: text,
            attributes: [
                .font: font,
                .paragraphStyle: paragraph
            ]
        )

        let framesetter = CTFramesetterCreateWithAttributedString(attr)
        let constraint = CGSize(width: safeWidth, height: 220)
        let suggested = CTFramesetterSuggestFrameSizeWithConstraints(
            framesetter,
            CFRange(location: 0, length: attr.length),
            nil,
            constraint,
            nil
        )
        let boxW = ceil(min(safeWidth, max(suggested.width + 6, 40)))
        let boxH = ceil(max(suggested.height + 6, fontSize + 8))

        let framePath = CGPath(rect: CGRect(x: 0, y: 0, width: boxW, height: boxH), transform: nil)
        let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: 0, length: attr.length), framePath, nil)

        let lines = CTFrameGetLines(frame) as? [CTLine] ?? []
        var origins = Array(repeating: CGPoint.zero, count: lines.count)
        CTFrameGetLineOrigins(frame, CFRange(location: 0, length: 0), &origins)

        let combinedCGPath = CGMutablePath()
        var samples: [CGPoint] = []
        var cumLengths: [CGFloat] = []
        var totalLength: CGFloat = 0

        for (lineIdx, line) in lines.enumerated() {
            let lineOrigin = origins[lineIdx]
            let runs = CTLineGetGlyphRuns(line) as? [CTRun] ?? []

            for run in runs {
                let runCount = CTRunGetGlyphCount(run)
                guard runCount > 0 else { continue }

                let attrs = CTRunGetAttributes(run) as NSDictionary
                let runFont: CTFont = {
                    if let rawFont = attrs[kCTFontAttributeName as String] {
                        return rawFont as! CTFont
                    }
                    return font as CTFont
                }()

                var glyphs = Array(repeating: CGGlyph(), count: runCount)
                var positions = Array(repeating: CGPoint.zero, count: runCount)
                CTRunGetGlyphs(run, CFRange(location: 0, length: runCount), &glyphs)
                CTRunGetPositions(run, CFRange(location: 0, length: runCount), &positions)

                for i in 0..<runCount {
                    guard let glyphPath = CTFontCreatePathForGlyph(runFont, glyphs[i], nil) else { continue }
                    let gx = lineOrigin.x + positions[i].x
                    let gy = lineOrigin.y + positions[i].y
                    // CoreText 坐标系原点在左下角，翻转至 SwiftUI 左上角坐标系
                    var transform = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: gx, ty: boxH - gy)
                    if let transformed = glyphPath.copy(using: &transform) {
                        combinedCGPath.addPath(transformed)
                        appendSamples(from: transformed, to: &samples, cumLengths: &cumLengths, totalLength: &totalLength)
                    }
                }
            }
        }

        // 将所有字形紧凑居中对齐到画布中心
        let rawBounds = combinedCGPath.boundingBoxOfPath
        var finalPath = Path(combinedCGPath)
        var finalSamples = samples
        let outW = max(boxW, rawBounds.width + 8)
        let outH = max(boxH, rawBounds.height + 10)

        if !rawBounds.isEmpty && !rawBounds.isInfinite {
            let shiftX = (outW - rawBounds.width) * 0.5 - rawBounds.minX
            let shiftY = (outH - rawBounds.height) * 0.5 - rawBounds.minY
            var shiftTransform = CGAffineTransform(translationX: shiftX, y: shiftY)
            if let shifted = combinedCGPath.copy(using: &shiftTransform) {
                finalPath = Path(shifted)
            }
            finalSamples = samples.map { CGPoint(x: $0.x + shiftX, y: $0.y + shiftY) }
        }

        return OutlineGeometry(
            text: text,
            widthBucket: widthBucket,
            boundingSize: CGSize(width: outW, height: outH),
            combinedPath: finalPath,
            samples: finalSamples,
            cumLengths: cumLengths,
            totalLength: totalLength
        )
    }

    private static func appendSamples(
        from cgPath: CGPath,
        to samples: inout [CGPoint],
        cumLengths: inout [CGFloat],
        totalLength: inout CGFloat
    ) {
        var current = CGPoint.zero
        var subpathStart = CGPoint.zero

        func pushPoint(_ pt: CGPoint, connect: Bool) {
            if let last = samples.last {
                let d = connect ? hypot(pt.x - last.x, pt.y - last.y) : 0.0
                if connect && d < 0.25 { return }
                totalLength += d
            } else {
                totalLength = 0
            }
            samples.append(pt)
            cumLengths.append(totalLength)
        }

        cgPath.applyWithBlock { elementPtr in
            let el = elementPtr.pointee
            switch el.type {
            case .moveToPoint:
                let p = el.points[0]
                current = p
                subpathStart = p
                pushPoint(p, connect: false)

            case .addLineToPoint:
                let p = el.points[0]
                let dist = hypot(p.x - current.x, p.y - current.y)
                let steps = max(1, Int(dist / 3.0))
                for s in 1...steps {
                    let t = CGFloat(s) / CGFloat(steps)
                    pushPoint(CGPoint(x: current.x + (p.x - current.x) * t, y: current.y + (p.y - current.y) * t), connect: true)
                }
                current = p

            case .addQuadCurveToPoint:
                let c = el.points[0]
                let p = el.points[1]
                let steps = 5
                for s in 1...steps {
                    let t = CGFloat(s) / CGFloat(steps)
                    let mt = 1 - t
                    let x = mt * mt * current.x + 2 * mt * t * c.x + t * t * p.x
                    let y = mt * mt * current.y + 2 * mt * t * c.y + t * t * p.y
                    pushPoint(CGPoint(x: x, y: y), connect: true)
                }
                current = p

            case .addCurveToPoint:
                let c1 = el.points[0]
                let c2 = el.points[1]
                let p = el.points[2]
                let steps = 6
                for s in 1...steps {
                    let t = CGFloat(s) / CGFloat(steps)
                    let mt = 1 - t
                    let x = mt * mt * mt * current.x + 3 * mt * mt * t * c1.x + 3 * mt * t * t * c2.x + t * t * t * p.x
                    let y = mt * mt * mt * current.y + 3 * mt * mt * t * c1.y + 3 * mt * t * t * c2.y + t * t * t * p.y
                    pushPoint(CGPoint(x: x, y: y), connect: true)
                }
                current = p

            case .closeSubpath:
                if hypot(subpathStart.x - current.x, subpathStart.y - current.y) > 0.25 {
                    pushPoint(subpathStart, connect: true)
                }
                current = subpathStart

            @unknown default:
                break
            }
        }
    }
}
