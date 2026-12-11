import SwiftUI

/// 成长树单叶槽位坐标模型（180 步 = 180 片真实记录叶）
struct CanopyLeafSlot: Identifiable, Sendable {
    let id: Int
    let nx: CGFloat
    let ny: CGFloat
    let angle: Double
    let size: CGFloat
    let hueShift: Double
    let hasDewBlossom: Bool
}

/// 成长树 6 大森境群落叶槽布局引擎（严格对齐共享真相源 ForestTreeCatalog.stepsPerTree）
enum ForestCanopyLayoutEngine {
    private static let cachedSlots: [[CanopyLeafSlot]] = ForestTreeCatalog.speciesList.map { buildLeafSlots(speciesId: $0.id) }

    static func slots(forSpeciesId speciesId: Int) -> [CanopyLeafSlot] {
        let idx = max(0, speciesId) % cachedSlots.count
        return cachedSlots[idx]
    }

    private static func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double {
        min(hi, max(lo, v))
    }

    private static func buildLeafSlots(speciesId: Int) -> [CanopyLeafSlot] {
        let total = ForestTreeCatalog.stepsPerTree
        var slots: [CanopyLeafSlot] = []
        slots.reserveCapacity(total)

        switch speciesId {
        case 0: // 林间古橡
            let early: [(Double, Double, Double, Double)] = [
                (0.49, 0.40, -12, 56), (0.35, 0.37, -34, 54), (0.64, 0.36, 30, 56),
                (0.25, 0.32, -48, 54), (0.75, 0.31, 44, 54), (0.50, 0.24, 6, 58),
                (0.38, 0.22, -22, 56), (0.62, 0.21, 20, 56), (0.18, 0.40, -58, 52),
                (0.82, 0.39, 54, 52), (0.49, 0.13, -4, 54), (0.32, 0.16, -30, 54)
            ]
            let tailDenom = Double(max(1, total - early.count))
            for i in 0..<total {
                let (nx, ny, angle, size): (Double, Double, Double, Double)
                if i < early.count {
                    (nx, ny, angle, size) = early[i]
                } else {
                    let k = Double(i - early.count + 1)
                    let golden = k * 2.3999632297
                    let r = sqrt(k / tailDenom)
                    nx = clamp(0.5 + cos(golden) * 0.43 * r + sin(k * 6.7) * 0.025, 0.07, 0.93)
                    ny = clamp(0.32 + sin(golden) * 0.26 * r + cos(k * 4.3) * 0.022, 0.06, 0.60)
                    angle = cos(golden) * 48.0 + sin(k * 3.1) * 16.0
                    size = (r < 0.72 ? 52.0 : 46.0) + Double((i * 13) % 10)
                }
                slots.append(CanopyLeafSlot(
                    id: i, nx: CGFloat(nx), ny: CGFloat(ny), angle: angle, size: CGFloat(size),
                    hueShift: Double(((i * 19) % 15) - 7) * 1.4,
                    hasDewBlossom: i > 0 && (i + 1) % 8 == 0
                ))
            }

        case 1: // 垂枝樱木
            let early: [(Double, Double, Double, Double)] = [
                (0.50, 0.26, -8, 58), (0.34, 0.30, -30, 56), (0.67, 0.28, 28, 56),
                (0.23, 0.39, -48, 54), (0.77, 0.37, 44, 54), (0.44, 0.15, -14, 56),
                (0.60, 0.16, 16, 56), (0.19, 0.50, -60, 50), (0.81, 0.49, 58, 50),
                (0.31, 0.47, -42, 52), (0.71, 0.46, 38, 52), (0.51, 0.37, 4, 54)
            ]
            let tailDenom = Double(max(1, total - early.count))
            for i in 0..<total {
                let (nx, ny, angle, size): (Double, Double, Double, Double)
                if i < early.count {
                    (nx, ny, angle, size) = early[i]
                } else {
                    let k = Double(i - early.count + 1)
                    let golden = k * 2.3999632297
                    let r = sqrt(k / tailDenom)
                    let baseNx = 0.5 + cos(golden) * 0.41 * r
                    let edgeDroop = pow(abs(baseNx - 0.5) * 2.0, 1.5) * 0.20
                    nx = clamp(baseNx + sin(k * 5.3) * 0.022, 0.08, 0.92)
                    ny = clamp(0.27 + sin(golden) * 0.20 * r + edgeDroop + cos(k * 3.7) * 0.02, 0.06, 0.64)
                    angle = (baseNx < 0.5 ? -1.0 : 1.0) * (22.0 + edgeDroop * 150.0)
                    size = (r < 0.65 ? 52.0 : 44.0) + Double((i * 11) % 10)
                }
                slots.append(CanopyLeafSlot(
                    id: i, nx: CGFloat(nx), ny: CGFloat(ny), angle: angle, size: CGFloat(size),
                    hueShift: Double(((i * 17) % 13) - 6) * 1.4,
                    hasDewBlossom: i > 0 && (i + 1) % 6 == 0
                ))
            }

        case 2: // 霜染红枫
            let early: [(Double, Double, Double, Double)] = [
                (0.50, 0.28, 0, 58), (0.34, 0.33, -26, 56), (0.66, 0.32, 24, 56),
                (0.21, 0.39, -44, 54), (0.79, 0.38, 42, 54), (0.42, 0.17, -14, 56),
                (0.58, 0.17, 14, 56), (0.15, 0.46, -54, 52), (0.85, 0.45, 52, 52),
                (0.50, 0.11, 2, 54), (0.29, 0.23, -32, 54), (0.71, 0.23, 32, 54)
            ]
            let tailDenom = Double(max(1, total - early.count))
            for i in 0..<total {
                let (nx, ny, angle, size): (Double, Double, Double, Double)
                if i < early.count {
                    (nx, ny, angle, size) = early[i]
                } else {
                    let k = Double(i - early.count + 1)
                    let golden = k * 2.3999632297
                    let r = sqrt(k / tailDenom)
                    nx = clamp(0.5 + cos(golden) * 0.44 * r + sin(k * 6.1) * 0.022, 0.07, 0.93)
                    ny = clamp(0.29 + sin(golden) * 0.22 * r + cos(k * 4.7) * 0.02, 0.06, 0.56)
                    angle = cos(golden) * 44.0 + sin(k * 2.9) * 14.0
                    size = (r < 0.70 ? 54.0 : 46.0) + Double((i * 13) % 10)
                }
                slots.append(CanopyLeafSlot(
                    id: i, nx: CGFloat(nx), ny: CGFloat(ny), angle: angle, size: CGFloat(size),
                    hueShift: Double(((i * 23) % 15) - 7) * 1.4,
                    hasDewBlossom: i > 0 && (i + 1) % 10 == 0
                ))
            }

        case 3: // 静雪冷杉
            let denom = Double(max(1, total - 1))
            for i in 0..<total {
                let t = Double(i) / denom
                let tierY = 0.11 + t * 0.60
                let halfSpan = 0.07 + t * 0.34
                let side: Double = (i % 2 == 0) ? 1.0 : -1.0
                let wave = sin(Double(i) * 1.93) * 0.55 + cos(Double(i) * 0.87) * 0.45
                slots.append(CanopyLeafSlot(
                    id: i,
                    nx: CGFloat(clamp(0.5 + wave * halfSpan * (i < 4 ? 0.25 : 1.0), 0.12, 0.88)),
                    ny: CGFloat(clamp(tierY + sin(Double(i) * 3.1) * 0.014, 0.08, 0.74)),
                    angle: side * (6.0 + t * 14.0),
                    size: CGFloat(50 + Int(t * 18.0) + (i % 7)),
                    hueShift: Double(((i * 11) % 7) - 3) * 1.1,
                    hasDewBlossom: i > 0 && (i + 1) % 15 == 0
                ))
            }

        case 4: // 溪涧翠竹
            let culmX: [Double] = [0.43, 0.50, 0.57]
            let tierDenom = Double(max(1, (total - 1) / 3))
            for i in 0..<total {
                let culmIdx = i % 3
                let culm = culmX[culmIdx]
                let tier = Double(i / 3) / tierDenom
                let yBase = 0.14 + (1.0 - tier) * 0.48
                let side: Double
                if culmIdx == 0 { side = (i % 4 == 0) ? 1.0 : -1.0 }
                else if culmIdx == 2 { side = (i % 4 == 0) ? -1.0 : 1.0 }
                else { side = ((i / 3) % 2 == 0) ? 1.0 : -1.0 }
                let reach = 0.032 + Double(i % 5) * 0.015 + abs(sin(Double(i) * 1.7)) * 0.024
                slots.append(CanopyLeafSlot(
                    id: i,
                    nx: CGFloat(clamp(culm + side * reach, 0.28, 0.72)),
                    ny: CGFloat(clamp(yBase + cos(Double(i) * 4.3) * 0.02, 0.10, 0.68)),
                    angle: side * (22.0 + Double(i % 4) * 11.0),
                    size: CGFloat(48 + ((i * 7) % 14)),
                    hueShift: Double(((i * 13) % 7) - 3) * 1.1,
                    hasDewBlossom: false
                ))
            }

        default: // 暖岸椰影
            let frondAngles: [Double] = [-162, -135, -108, -76, -46, -18, 12, 38, -122, -58]
            let ringDenom = Double(max(1, (total - 1) / frondAngles.count))
            for i in 0..<total {
                let baseDeg = frondAngles[i % frondAngles.count]
                let ring = Double(i / frondAngles.count) / ringDenom
                let rad = baseDeg * .pi / 180.0
                let radius = 0.06 + ring * 0.22
                let droop = pow(ring, 1.5) * 0.10
                slots.append(CanopyLeafSlot(
                    id: i,
                    nx: CGFloat(clamp(0.47 + cos(rad) * radius + sin(Double(i) * 5.7) * 0.012, 0.12, 0.88)),
                    ny: CGFloat(clamp(0.18 + sin(rad) * radius * 0.70 + droop + cos(Double(i) * 4.9) * 0.012, 0.06, 0.46)),
                    angle: baseDeg + 45.0 + sin(Double(i) * 2.3) * 8.0,
                    size: CGFloat(70 + Int((1.0 - ring * 0.25) * 18.0) + (i % 9)),
                    hueShift: Double(((i * 15) % 7) - 3) * 1.0,
                    hasDewBlossom: false
                ))
            }
        }
        return slots
    }
}
