import SwiftUI

/// 单日压花叶片在棉纸画布上的确定性排版节点（每自然月最多 31 枚）
struct FolioDayNode: Identifiable, Equatable {
    let id: String
    let day: Int
    let normalizedPoint: CGPoint
    let angleRadians: Double
    let scale: CGFloat
    let tier: Int
    let dayBucket: ShineDayBucket
}

/// 往月布局缓存（往月数据不变时 100% 命中缓存，零重复排布计算）
@MainActor
enum FolioMonthLayoutCache {
    private static var cache: [String: [FolioDayNode]] = [:]

    static func nodes(for bucket: ShineMonthBucket) -> [FolioDayNode] {
        let key = "\(bucket.id)_\(bucket.recordCount)_\(bucket.totalWeightedSteps)"
        if let cached = cache[key] {
            return cached
        }
        let computed = computeLayout(for: bucket)
        if cache.count > 120 {
            cache.removeAll(keepingCapacity: true)
        }
        cache[key] = computed
        return computed
    }

    private static func computeLayout(for bucket: ShineMonthBucket) -> [FolioDayNode] {
        let days = bucket.days
        guard !days.isEmpty else { return [] }
        let count = days.count
        let goldenAngle = 2.399963229728653

        var points: [CGPoint] = []
        points.reserveCapacity(count)

        for (idx, d) in days.enumerated() {
            let hash = Double(((bucket.year * 131 + bucket.month * 37 + d.day * 19 + idx * 7) % 97)) / 97.0
            let t = (Double(idx) + 0.55) / Double(max(1, count))
            let radial = count == 1 ? 0.04 : (0.09 + 0.30 * sqrt(t))
            let theta = Double(idx) * goldenAngle + Double(bucket.month) * 0.52 + (hash - 0.5) * 0.35
            let rawX = 0.50 + cos(theta) * radial * 0.92
            let rawY = 0.50 + sin(theta) * radial * 0.88
            points.append(
                CGPoint(
                    x: min(0.86, max(0.14, rawX)),
                    y: min(0.85, max(0.15, rawY))
                )
            )
        }

        // 轻量排斥迭代（N <= 31，确保单月满 31 天仍疏朗不重叠）
        let minDist: CGFloat = count <= 12 ? 0.165 : (count <= 22 ? 0.135 : 0.112)
        if count > 1 {
            for _ in 0..<6 {
                for i in 0..<count {
                    for j in (i + 1)..<count {
                        let dx = points[j].x - points[i].x
                        let dy = points[j].y - points[i].y
                        let dist = hypot(dx, dy)
                        if dist < minDist {
                            let safeDist = max(dist, 0.001)
                            let push = (minDist - dist) * 0.42
                            let ux = (dist < 0.001) ? cos(CGFloat(i + 1)) : dx / safeDist
                            let uy = (dist < 0.001) ? sin(CGFloat(j + 1)) : dy / safeDist
                            points[i].x = min(0.87, max(0.13, points[i].x - ux * push))
                            points[i].y = min(0.86, max(0.14, points[i].y - uy * push))
                            points[j].x = min(0.87, max(0.13, points[j].x + ux * push))
                            points[j].y = min(0.86, max(0.14, points[j].y + uy * push))
                        }
                    }
                }
            }
        }

        return days.enumerated().map { idx, dayBucket in
            let angleSeed = Double(((bucket.month * 23 + dayBucket.day * 41) % 60) - 30) / 30.0
            let angle = angleSeed * 0.44
            let tier = dayBucket.botanicalTier
            let scale: CGFloat = tier == 3 ? 1.12 : (tier == 2 ? 1.02 : 0.92)
            return FolioDayNode(
                id: dayBucket.id,
                day: dayBucket.day,
                normalizedPoint: points[idx],
                angleRadians: angle,
                scale: scale,
                tier: tier,
                dayBucket: dayBucket
            )
        }
    }
}

/// 单页棉纸压花画布：100% 批绘 Canvas（≤ 31 枚「1 日 1 枝/叶」），支持精准点击展开当日全部记录
struct FolioMonthCanvasView: View {
    let bucket: ShineMonthBucket?
    let year: Int
    let month: Int
    let selectedDayId: String?
    let isDark: Bool
    let onSelectDay: (ShineDayBucket) -> Void

    @State private var canvasSize: CGSize = CGSize(width: 340, height: 340)

    private var leafAssetName: String {
        if let bucket {
            return bucket.leafAssetName
        }
        let dummy = ShineMonthBucket(id: "", year: year, month: month, days: [], recordCount: 0, totalWeightedSteps: 0)
        return dummy.leafAssetName
    }

    private var nodes: [FolioDayNode] {
        guard let bucket else { return [] }
        return FolioMonthLayoutCache.nodes(for: bucket)
    }

    var body: some View {
        let paperBg = isDark ? Color(hex: 0x19221D) : Color(hex: 0xFBF8F1)
        let paperBorder = isDark ? Color.white.opacity(0.10) : Color(hex: 0xD8CFC0).opacity(0.85)
        let lineStroke = isDark ? Color.white.opacity(0.06) : Color(hex: 0xB8AD99).opacity(0.32)
        let stemColor = isDark ? Color(hex: 0x7DA88E).opacity(0.20) : Color(hex: 0x6F8E78).opacity(0.18)
        let inkHint = isDark ? Color(hex: 0x99A99E) : Color(hex: 0x7A7367)
        let currentNodes = nodes

        Canvas { ctx, size in
            let w = size.width
            let h = size.height

            // 1. 细腻手帐内框与极淡枝蔓底纹
            let insetRect = CGRect(x: 12, y: 12, width: max(0, w - 24), height: max(0, h - 24))
            ctx.stroke(
                Path(roundedRect: insetRect, cornerRadius: 16),
                with: .color(lineStroke),
                lineWidth: 0.8
            )

            var vine = Path()
            vine.move(to: CGPoint(x: w * 0.14, y: h * 0.86))
            vine.addCurve(
                to: CGPoint(x: w * 0.84, y: h * 0.18),
                control1: CGPoint(x: w * 0.36, y: h * 0.68),
                control2: CGPoint(x: w * 0.56, y: h * 0.32)
            )
            ctx.stroke(vine, with: .color(stemColor), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))

            let resolvedLeaf = ctx.resolve(Image(leafAssetName))

            if currentNodes.isEmpty {
                // 空月雅致水印留白
                ctx.drawLayer { layer in
                    layer.opacity = isDark ? 0.24 : 0.28
                    layer.translateBy(x: w * 0.50, y: h * 0.45)
                    layer.rotate(by: .radians(-0.22))
                    layer.draw(resolvedLeaf, in: CGRect(x: -24, y: -24, width: 48, height: 48))
                }
                return
            }

            // 2. 批绘 ≤ 31 枚压花节点（tier 1 单叶 / tier 2 双叶小枝 / tier 3 繁花露珠）
            for node in currentNodes {
                let cx = node.normalizedPoint.x * w
                let cy = node.normalizedPoint.y * h
                let baseSide: CGFloat = 34.0 * node.scale
                let isSelected = (selectedDayId == node.id)

                if isSelected {
                    let ringRect = CGRect(x: cx - 26, y: cy - 26, width: 52, height: 52)
                    ctx.stroke(
                        Path(ellipseIn: ringRect),
                        with: .color(BotanicalTheme.primary.opacity(0.62)),
                        style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])
                    )
                }

                ctx.drawLayer { layer in
                    layer.translateBy(x: cx, y: cy)
                    layer.rotate(by: .radians(node.angleRadians))

                    if node.tier >= 2 {
                        // 小枝连线与斜生次叶
                        var twig = Path()
                        twig.move(to: CGPoint(x: -4, y: 12))
                        twig.addQuadCurve(to: CGPoint(x: 8, y: -9), control: CGPoint(x: 2, y: 2))
                        layer.stroke(
                            twig,
                            with: .color(stemColor.opacity(2.2)),
                            style: StrokeStyle(lineWidth: 1.2, lineCap: .round)
                        )
                        layer.drawLayer { sub in
                            sub.translateBy(x: 10, y: -8)
                            sub.rotate(by: .radians(0.58))
                            sub.draw(resolvedLeaf, in: CGRect(x: -11, y: -11, width: 22, height: 22))
                        }
                    }

                    if node.tier >= 3 {
                        // 第三片对称小叶 + 温润浅金露珠高光点
                        layer.drawLayer { sub in
                            sub.translateBy(x: -10, y: -4)
                            sub.rotate(by: .radians(-0.66))
                            sub.draw(resolvedLeaf, in: CGRect(x: -10, y: -10, width: 20, height: 20))
                        }
                        let dewRect = CGRect(x: 7, y: -16, width: 6.5, height: 6.5)
                        layer.fill(Path(ellipseIn: dewRect), with: .color(Color(hex: 0xE5BD73)))
                        let specRect = CGRect(x: 8.5, y: -14.8, width: 2.2, height: 2.2)
                        layer.fill(Path(ellipseIn: specRect), with: .color(Color.white.opacity(0.82)))
                    }

                    // 主水彩压花叶
                    let r = baseSide * 0.5
                    layer.draw(resolvedLeaf, in: CGRect(x: -r, y: -r, width: baseSide, height: baseSide))
                }

                // 极细日期小注（仅标记几号，零考勤压迫感）
                let label = Text("\(node.day)")
                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                    .foregroundColor(inkHint.opacity(0.84))
                ctx.draw(
                    label,
                    at: CGPoint(x: cx, y: cy + baseSide * 0.54),
                    anchor: .top
                )
            }
        }
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { canvasSize = geo.size }
                    .onChange(of: geo.size) { newSize in canvasSize = newSize }
            }
        )
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(paperBg)
                .shadow(color: Color.black.opacity(isDark ? 0.28 : 0.06), radius: 14, y: 6)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(paperBorder, lineWidth: 1.0)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .contentShape(Rectangle())
        .gesture(
            SpatialTapGesture()
                .onEnded { value in
                    guard !currentNodes.isEmpty else { return }
                    let w = max(1, canvasSize.width)
                    let h = max(1, canvasSize.height)
                    let tap = value.location
                    var bestNode: FolioDayNode? = nil
                    var bestDist: CGFloat = 38.0
                    for node in currentNodes {
                        let px = node.normalizedPoint.x * w
                        let py = node.normalizedPoint.y * h
                        let d = hypot(tap.x - px, tap.y - py)
                        if d < bestDist {
                            bestDist = d
                            bestNode = node
                        }
                    }
                    if let hit = bestNode {
                        SensoryFeedbackService.shared.lightTap()
                        onSelectDay(hit.dayBucket)
                    }
                }
        )
    }
}

/// 年度 12 格微缩月画预览（极轻 Canvas 批绘，3 年 36 个月滚动 120Hz 零卡顿）
struct FolioMiniMonthCanvasView: View {
    let bucket: ShineMonthBucket?
    let year: Int
    let month: Int
    let isDark: Bool

    private var nodes: [FolioDayNode] {
        guard let bucket else { return [] }
        return FolioMonthLayoutCache.nodes(for: bucket)
    }

    var body: some View {
        let leafColor = Color(hex: 0x3C7C5D)
        let goldColor = Color(hex: 0xD9A958)
        let currentNodes = nodes

        Canvas { ctx, size in
            let w = size.width
            let h = size.height

            if currentNodes.isEmpty {
                let dotRect = CGRect(x: w * 0.5 - 2, y: h * 0.5 - 2, width: 4, height: 4)
                ctx.fill(
                    Path(ellipseIn: dotRect),
                    with: .color((isDark ? Color.white : Color(hex: 0x9C9283)).opacity(0.18))
                )
                return
            }

            for node in currentNodes {
                let px = node.normalizedPoint.x * w
                let py = node.normalizedPoint.y * h
                let r: CGFloat = node.tier >= 3 ? 3.2 : (node.tier == 2 ? 2.5 : 2.0)
                let rect = CGRect(x: px - r, y: py - r, width: r * 2, height: r * 2)
                ctx.fill(
                    Path(ellipseIn: rect),
                    with: .color((node.tier >= 3 ? goldColor : leafColor).opacity(0.86))
                )
            }
        }
    }
}
