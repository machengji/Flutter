import SwiftUI
import UIKit
import CoreText

/// 基于 CoreText 实时提取真实字形矢量轮廓，用 4 帧日系手绘线香烟花关键帧插画沿文字笔画边缘零偏移燃烧
struct TextOutlineBurnView: View {
    let text: String
    let fontSize: CGFloat
    let maxWidth: CGFloat
    let idleColor: Color
    let litColor: Color
    let isCharging: Bool
    let progress: Double
    let chargeTime: Double

    private static let sparklerFrames: [String] = [
        "IllustSparklerFrame1",
        "IllustSparklerFrame2",
        "IllustSparklerFrame3",
        "IllustSparklerFrame4"
    ]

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

        // 关键帧切换频率随马达震动加速（10fps -> 20fps），丝滑呈现滋滋燃烧的线香烟花
        let fps = 10.0 + p * 10.0
        let frameIndex = Int(chargeTime * fps) % Self.sparklerFrames.count
        let trailFrameIndex = (frameIndex + 3) % Self.sparklerFrames.count
        let pulseFreq = 16.0 + p * 26.0
        let flicker = isCharging ? (0.5 + 0.5 * sin(chargeTime * pulseFreq * Double.pi * 2.0)) : 0.0

        // 严格锁定外层尺寸为 geo.boundingSize，绝不被溢出特效撑大，确保 0.0pt 精确居中对齐！
        ZStack(alignment: .topLeading) {
            // 1. 原始文字实心字形（大小严格锁定 1.0 不放大）
            geo.combinedPath
                .fill(idleColor)
                .overlay {
                    if isCharging && p > 0.005 {
                        geo.combinedPath
                            .fill(litColor.opacity(0.24 + 0.44 * p))
                    }
                }

            if isCharging && p > 0.004 {
                // 2. 已烧过的真实笔画边缘：精致纤细的暖金琥珀余烬描边
                geo.combinedPath
                    .trimmedPath(from: 0, to: CGFloat(p))
                    .stroke(
                        Color(hex: 0xE59824).opacity(0.75 + 0.22 * flicker),
                        style: StrokeStyle(lineWidth: 1.25, lineCap: .round, lineJoin: .round)
                    )
                    .shadow(color: Color(hex: 0xF59E0B).opacity(0.55), radius: 2.5)

                // 3. 燃点后方紧随的炽白金火线拖尾
                geo.combinedPath
                    .trimmedPath(from: CGFloat(max(0.0, p - 0.045)), to: CGFloat(p))
                    .stroke(
                        Color(hex: 0xFFF3B0),
                        style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round)
                    )
                    .shadow(color: Color(hex: 0xF97316).opacity(0.80), radius: 4.0)
            }
        }
        .frame(width: geo.boundingSize.width, height: geo.boundingSize.height, alignment: .topLeading)
        // 层 1（精确共享 0..boundingSize 坐标系）：4 帧手绘线香烟花关键帧严格 0.0pt 锁定在当前燃烧笔画边缘
        .overlay(alignment: .topLeading) {
            if isCharging && p > 0.004, let head = geo.pointAndTangent(at: p) {
                let sparklerSize: CGFloat = CGFloat(54.0 + 22.0 * p + 6.0 * flicker)
                let rotDeg = (chargeTime * (45.0 + 65.0 * p)).truncatingRemainder(dividingBy: 360.0)

                ZStack {
                    if let trail = geo.pointAndTangent(at: max(0.0, p - 0.022)) {
                        Image(Self.sparklerFrames[trailFrameIndex])
                            .resizable()
                            .scaledToFit()
                            .frame(width: sparklerSize * 0.70, height: sparklerSize * 0.70)
                            .rotationEffect(.degrees(-rotDeg * 0.6))
                            .opacity(0.52)
                            .position(x: trail.point.x, y: trail.point.y)
                    }

                    Image(Self.sparklerFrames[frameIndex])
                        .resizable()
                        .scaledToFit()
                        .frame(width: sparklerSize, height: sparklerSize)
                        .rotationEffect(.degrees(rotDeg * 0.35))
                        .shadow(color: Color(hex: 0xF59E0B).opacity(0.55), radius: 6)
                        .position(x: head.point.x, y: head.point.y)
                }
                .frame(width: geo.boundingSize.width, height: geo.boundingSize.height)
                .allowsHitTesting(false)
            }
        }
        // 层 2（默认居中溢出画布，pad=76 居中对齐后画布 (pad, pad) 与文字 (0, 0) 严格 0.0pt 重合）
        .overlay {
            if isCharging && p > 0.004, let head = geo.pointAndTangent(at: p) {
                fallingEmberOverlay(
                    headPoint: head.point,
                    tangent: head.tangent,
                    progress: p,
                    chargeTime: chargeTime,
                    boxSize: geo.boundingSize
                )
            }
        }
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

    /// 辅助细碎重力坠落金丝火星（使用固定 padding 居中定位，绝不偏移原坐标系）
    private func fallingEmberOverlay(
        headPoint: CGPoint,
        tangent: CGVector,
        progress: Double,
        chargeTime: Double,
        boxSize: CGSize
    ) -> some View {
        let pad: CGFloat = 76
        let palette: [Color] = [
            Color(hex: 0xFFFDF5),
            Color(hex: 0xFFE38F),
            Color(hex: 0xF59E0B),
            Color(hex: 0xFB7185)
        ]

        return Canvas { context, _ in
            let ox = headPoint.x + pad
            let oy = headPoint.y + pad
            let count = 18
            let rate = 1.9 + progress * 2.0
            let baseAngle = atan2(Double(-tangent.dy), Double(-tangent.dx))

            for i in 0..<count {
                let h1 = Double((i * 7919 + 104729) % 1000) / 1000.0
                let h2 = Double((i * 3571 + 4219) % 1000) / 1000.0
                let h3 = Double((i * 6133 + 1811) % 1000) / 1000.0

                let life = (chargeTime * rate * (0.70 + 0.60 * h1) + h2).truncatingRemainder(dividingBy: 1.0)
                let angle = (i % 3 == 0) ? (h3 * Double.pi * 2.0) : (baseAngle + (h3 - 0.5) * 2.2)
                let speed = 22.0 + h1 * (38.0 + 30.0 * progress)
                let vx = CGFloat(cos(angle) * speed)
                let vy = CGFloat(sin(angle) * speed - 10.0)
                let gravity: CGFloat = 128.0

                let px = ox + vx * CGFloat(life)
                let py = oy + vy * CGFloat(life) + gravity * CGFloat(life * life)
                let alpha = max(0.0, min(1.0, (1.0 - life) * (life < 0.08 ? life / 0.08 : 1.0)))
                let r = CGFloat((0.9 + 1.5 * h2) * (1.0 - life * 0.60))
                let color = palette[i % palette.count].opacity(alpha)

                let tailX = px - vx * 0.036
                let tailY = py - (vy + 2.0 * gravity * CGFloat(life)) * 0.036
                var streak = Path()
                streak.move(to: CGPoint(x: tailX, y: tailY))
                streak.addLine(to: CGPoint(x: px, y: py))
                context.stroke(streak, with: .color(color.opacity(0.75)), lineWidth: max(0.65, r * 0.7))

                let dot = Path(ellipseIn: CGRect(x: px - r, y: py - r, width: r * 2, height: r * 2))
                context.fill(dot, with: .color(color))
            }
        }
        .frame(width: boxSize.width + pad * 2, height: boxSize.height + pad * 2)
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
                    var transform = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: gx, ty: boxH - gy)
                    if let transformed = glyphPath.copy(using: &transform) {
                        combinedCGPath.addPath(transformed)
                        appendSamples(from: transformed, to: &samples, cumLengths: &cumLengths, totalLength: &totalLength)
                    }
                }
            }
        }

        let rawBounds = combinedCGPath.boundingBoxOfPath
        var finalPath = Path(combinedCGPath)
        var finalSamples = samples
        let outW = min(safeWidth, max(boxW, rawBounds.width + 6))
        let outH = max(boxH, rawBounds.height + 8)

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
