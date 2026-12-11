import SwiftUI
import SceneKit
import Metal
import UIKit

/// Opal 级 3D 釉面/玉石/琥珀信物场景工厂与共享缩略图渲染器
enum Collectible3DArtifactFactory {
    static func makeScene(for spec: EcoCollectibleSpec, isDark: Bool, unlocked: Bool, interactive: Bool) -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = UIColor.clear

        let camNode = SCNNode()
        let cam = SCNCamera()
        cam.fieldOfView = 32
        cam.zNear = 0.1
        cam.zFar = 20
        camNode.camera = cam
        camNode.position = SCNVector3(0, 0.9, 3.6)
        camNode.look(at: SCNVector3(0, 0.05, 0))
        scene.rootNode.addChildNode(camNode)

        let key = SCNNode()
        let kLight = SCNLight()
        kLight.type = .directional
        kLight.color = UIColor(red: 1.0, green: 0.97, blue: 0.90, alpha: 1.0)
        kLight.intensity = isDark ? 1050 : 1220
        key.light = kLight
        key.eulerAngles = SCNVector3(-0.7, 0.55, 0)
        scene.rootNode.addChildNode(key)

        let rim = SCNNode()
        let rLight = SCNLight()
        rLight.type = .directional
        rLight.color = UIColor(red: 0.72, green: 0.90, blue: 0.85, alpha: 1.0)
        rLight.intensity = 620
        rim.light = rLight
        rim.eulerAngles = SCNVector3(0.3, -2.2, 0)
        scene.rootNode.addChildNode(rim)

        let amb = SCNNode()
        let aLight = SCNLight()
        aLight.type = .ambient
        aLight.color = isDark ? UIColor(white: 0.25, alpha: 1) : UIColor(white: 0.65, alpha: 1)
        aLight.intensity = 520
        amb.light = aLight
        scene.rootNode.addChildNode(amb)

        let artifact = buildGeometryNode(spec: spec, unlocked: unlocked, isDark: isDark)
        scene.rootNode.addChildNode(artifact)

        if interactive && !UISnapshotLaunchConfig.isEnabled {
            let spin = SCNAction.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 14.0)
            artifact.runAction(.repeatForever(spin))
        } else {
            artifact.eulerAngles = SCNVector3(0.14, 0.48, -0.06)
        }

        return scene
    }

    private static func makeMaterial(hex: UInt32, rarity: EcoCollectibleRarity, unlocked: Bool, isDark: Bool, isAccent: Bool = false) -> SCNMaterial {
        let mat = SCNMaterial()
        mat.lightingModel = .physicallyBased
        if !unlocked {
            mat.diffuse.contents = isDark
                ? UIColor(white: 0.24, alpha: 0.85)
                : UIColor(white: 0.74, alpha: 0.85)
            mat.roughness.contents = 0.68
            mat.metalness.contents = 0.08
            return mat
        }

        let baseColor = UIColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: 1.0
        )
        mat.diffuse.contents = baseColor

        switch rarity {
        case .evergreen:
            mat.roughness.contents = isAccent ? 0.22 : 0.34
            mat.metalness.contents = isAccent ? 0.18 : 0.05
        case .dew:
            mat.roughness.contents = 0.10
            mat.metalness.contents = isAccent ? 0.25 : 0.08
            mat.emission.contents = baseColor.withAlphaComponent(isDark ? 0.28 : 0.08)
        case .spirit:
            mat.roughness.contents = isAccent ? 0.16 : 0.24
            mat.metalness.contents = isAccent ? 0.62 : 0.15
            mat.emission.contents = baseColor.withAlphaComponent(isDark ? 0.22 : 0.06)
        case .relic:
            mat.roughness.contents = 0.15
            mat.metalness.contents = isAccent ? 0.88 : 0.32
            mat.emission.contents = baseColor.withAlphaComponent(isDark ? 0.34 : 0.12)
        }
        return mat
    }

    private static func buildGeometryNode(spec: EcoCollectibleSpec, unlocked: Bool, isDark: Bool) -> SCNNode {
        let root = SCNNode()
        let pMat = makeMaterial(hex: spec.primaryHex, rarity: spec.rarity, unlocked: unlocked, isDark: isDark, isAccent: false)
        let sMat = makeMaterial(hex: spec.secondaryHex, rarity: spec.rarity, unlocked: unlocked, isDark: isDark, isAccent: true)

        switch spec.shapeKind {
        case .sproutDrop:
            let drop = SCNSphere(radius: 0.56)
            drop.materials = [pMat]
            let dn = SCNNode(geometry: drop)
            dn.scale = SCNVector3(0.88, 1.24, 0.88)
            root.addChildNode(dn)

            let inner = SCNSphere(radius: 0.28)
            inner.materials = [sMat]
            let inNode = SCNNode(geometry: inner)
            inNode.position = SCNVector3(0, -0.05, 0.22)
            root.addChildNode(inNode)

        case .teaCup:
            let cup = SCNCylinder(radius: 0.58, height: 0.68)
            cup.materials = [pMat]
            let cn = SCNNode(geometry: cup)
            root.addChildNode(cn)

            let rim = SCNTorus(ringRadius: 0.56, pipeRadius: 0.06)
            rim.materials = [sMat]
            let rn = SCNNode(geometry: rim)
            rn.position = SCNVector3(0, 0.34, 0)
            root.addChildNode(rn)

        case .acornGem:
            let nut = SCNSphere(radius: 0.52)
            nut.materials = [pMat]
            let nn = SCNNode(geometry: nut)
            nn.scale = SCNVector3(0.88, 1.12, 0.88)
            nn.position = SCNVector3(0, -0.10, 0)
            root.addChildNode(nn)

            let cap = SCNSphere(radius: 0.56)
            cap.materials = [sMat]
            let capNode = SCNNode(geometry: cap)
            capNode.scale = SCNVector3(1.02, 0.52, 1.02)
            capNode.position = SCNVector3(0, 0.30, 0)
            root.addChildNode(capNode)

            let stem = SCNCylinder(radius: 0.055, height: 0.26)
            stem.materials = [sMat]
            let stNode = SCNNode(geometry: stem)
            stNode.position = SCNVector3(0, 0.62, 0)
            root.addChildNode(stNode)

        case .mossStone:
            let stone = SCNSphere(radius: 0.68)
            stone.materials = [pMat]
            let sn = SCNNode(geometry: stone)
            sn.scale = SCNVector3(1.16, 0.68, 0.92)
            root.addChildNode(sn)

            let patch = SCNSphere(radius: 0.44)
            patch.materials = [sMat]
            let pn = SCNNode(geometry: patch)
            pn.scale = SCNVector3(1.0, 0.42, 0.9)
            pn.position = SCNVector3(0.12, 0.30, 0.08)
            root.addChildNode(pn)

        case .bambooSpoon:
            let handle = SCNCylinder(radius: 0.09, height: 1.48)
            handle.materials = [pMat]
            let hn = SCNNode(geometry: handle)
            hn.eulerAngles = SCNVector3(0, 0, 0.42)
            root.addChildNode(hn)

            let bowl = SCNSphere(radius: 0.26)
            bowl.materials = [sMat]
            let bn = SCNNode(geometry: bowl)
            bn.scale = SCNVector3(1.1, 0.45, 0.8)
            bn.position = SCNVector3(-0.32, -0.58, 0)
            root.addChildNode(bn)

        case .incenseBurner:
            let pot = SCNSphere(radius: 0.56)
            pot.materials = [pMat]
            let pn = SCNNode(geometry: pot)
            pn.scale = SCNVector3(1.08, 0.76, 1.08)
            root.addChildNode(pn)

            let ring = SCNTorus(ringRadius: 0.36, pipeRadius: 0.055)
            ring.materials = [sMat]
            let rn = SCNNode(geometry: ring)
            rn.position = SCNVector3(0, 0.38, 0)
            root.addChildNode(rn)

        case .dawnCrescent:
            let outer = SCNTorus(ringRadius: 0.56, pipeRadius: 0.16)
            outer.materials = [pMat]
            let on = SCNNode(geometry: outer)
            on.eulerAngles = SCNVector3(0.35, 0, 0.4)
            root.addChildNode(on)

            let star = SCNPyramid(width: 0.26, height: 0.42, length: 0.26)
            star.materials = [sMat]
            let stn = SCNNode(geometry: star)
            stn.position = SCNVector3(0.24, 0.18, 0.14)
            root.addChildNode(stn)

        case .nightLantern:
            let frame = SCNBox(width: 0.72, height: 0.96, length: 0.72, chamferRadius: 0.16)
            frame.materials = [pMat]
            root.addChildNode(SCNNode(geometry: frame))

            let core = SCNSphere(radius: 0.30)
            core.materials = [sMat]
            let cn = SCNNode(geometry: core)
            cn.position = SCNVector3(0, 0.04, 0.32)
            root.addChildNode(cn)

        case .starHourglass:
            for dir: Float in [-1, 1] {
                let cone = SCNCone(topRadius: dir > 0 ? 0.48 : 0.04, bottomRadius: dir > 0 ? 0.04 : 0.48, height: 0.58)
                cone.materials = [pMat]
                let n = SCNNode(geometry: cone)
                n.position = SCNVector3(0, dir * 0.30, 0)
                root.addChildNode(n)

                let cap = SCNCylinder(radius: 0.54, height: 0.08)
                cap.materials = [sMat]
                let capN = SCNNode(geometry: cap)
                capN.position = SCNVector3(0, dir * 0.62, 0)
                root.addChildNode(capN)
            }

        case .windChime:
            let bell = SCNCone(topRadius: 0.24, bottomRadius: 0.62, height: 0.78)
            bell.materials = [pMat]
            let bn = SCNNode(geometry: bell)
            bn.position = SCNVector3(0, 0.12, 0)
            root.addChildNode(bn)

            let clapper = SCNSphere(radius: 0.14)
            clapper.materials = [sMat]
            let cn = SCNNode(geometry: clapper)
            cn.position = SCNVector3(0, -0.34, 0)
            root.addChildNode(cn)

        case .lowBatteryShell:
            let shell = SCNSphere(radius: 0.62)
            shell.materials = [pMat]
            let sn = SCNNode(geometry: shell)
            sn.scale = SCNVector3(1.12, 0.85, 0.76)
            root.addChildNode(sn)

            let pearl = SCNSphere(radius: 0.22)
            pearl.materials = [sMat]
            let pn = SCNNode(geometry: pearl)
            pn.position = SCNVector3(0, -0.05, 0.46)
            root.addChildNode(pn)

        case .birdFigurine:
            let body = SCNSphere(radius: 0.54)
            body.materials = [pMat]
            let bn = SCNNode(geometry: body)
            bn.scale = SCNVector3(0.95, 0.92, 1.12)
            root.addChildNode(bn)

            let belly = SCNSphere(radius: 0.40)
            belly.materials = [sMat]
            let bel = SCNNode(geometry: belly)
            bel.position = SCNVector3(0, -0.10, 0.22)
            root.addChildNode(bel)

            let crest = SCNSphere(radius: 0.20)
            crest.materials = [pMat]
            let cr = SCNNode(geometry: crest)
            cr.scale = SCNVector3(1.5, 0.36, 0.8)
            cr.position = SCNVector3(0.08, 0.52, 0)
            cr.eulerAngles = SCNVector3(0, 0, -0.25)
            root.addChildNode(cr)

        case .ginkgoAmber:
            let slab = SCNBox(width: 0.96, height: 1.08, length: 0.28, chamferRadius: 0.14)
            slab.materials = [pMat]
            root.addChildNode(SCNNode(geometry: slab))

            let fan = SCNCone(topRadius: 0.40, bottomRadius: 0.04, height: 0.52)
            fan.materials = [sMat]
            let fn = SCNNode(geometry: fan)
            fn.scale = SCNVector3(1.1, 1.0, 0.28)
            fn.position = SCNVector3(0, 0.05, 0.14)
            root.addChildNode(fn)

        case .crystalCluster:
            let angles: [(Float, Float, Float, CGFloat)] = [
                (0, 0, 0, 1.25),
                (-0.28, -0.1, 0.32, 0.92),
                (0.28, -0.14, -0.28, 0.86),
                (0.04, -0.16, 0.18, 0.78)
            ]
            for (idx, a) in angles.enumerated() {
                let prism = SCNPyramid(width: 0.42, height: a.3, length: 0.42)
                prism.materials = [idx == 0 ? pMat : sMat]
                let n = SCNNode(geometry: prism)
                n.position = SCNVector3(a.0, a.1 - 0.36, 0)
                n.eulerAngles = SCNVector3(a.3 > 0.9 ? 0.1 : -0.2, Float(idx) * 0.8, a.2)
                root.addChildNode(n)
            }

        case .magnoliaBud:
            for i in 0..<4 {
                let petal = SCNSphere(radius: 0.34)
                petal.materials = [i % 2 == 0 ? pMat : sMat]
                let pn = SCNNode(geometry: petal)
                let ang = Float(i) * .pi * 0.5
                pn.scale = SCNVector3(0.65, 1.45, 0.45)
                pn.position = SCNVector3(cos(ang) * 0.16, 0.05, sin(ang) * 0.16)
                pn.eulerAngles = SCNVector3(sin(ang) * 0.24, ang, -cos(ang) * 0.24)
                root.addChildNode(pn)
            }

        case .waxSeal:
            let disc = SCNCylinder(radius: 0.64, height: 0.22)
            disc.materials = [pMat]
            let dn = SCNNode(geometry: disc)
            dn.eulerAngles = SCNVector3(.pi * 0.5, 0, 0)
            root.addChildNode(dn)

            let ring = SCNTorus(ringRadius: 0.48, pipeRadius: 0.055)
            ring.materials = [sMat]
            let rn = SCNNode(geometry: ring)
            rn.eulerAngles = SCNVector3(.pi * 0.5, 0, 0)
            rn.position = SCNVector3(0, 0, 0.10)
            root.addChildNode(rn)

        case .pineconeAmber:
            for i in 0..<4 {
                let tier = SCNCone(topRadius: CGFloat(0.24 - Double(i) * 0.04), bottomRadius: CGFloat(0.56 - Double(i) * 0.10), height: 0.36)
                tier.materials = [i % 2 == 0 ? pMat : sMat]
                let tn = SCNNode(geometry: tier)
                tn.position = SCNVector3(0, Float(i) * 0.22 - 0.32, 0)
                root.addChildNode(tn)
            }

        case .forestCompass:
            let body = SCNCylinder(radius: 0.66, height: 0.20)
            body.materials = [pMat]
            let bn = SCNNode(geometry: body)
            bn.eulerAngles = SCNVector3(.pi * 0.5, 0, 0)
            root.addChildNode(bn)

            let bezel = SCNTorus(ringRadius: 0.66, pipeRadius: 0.06)
            bezel.materials = [sMat]
            let bzn = SCNNode(geometry: bezel)
            bzn.eulerAngles = SCNVector3(.pi * 0.5, 0, 0)
            root.addChildNode(bzn)

            let needle = SCNPyramid(width: 0.18, height: 0.82, length: 0.12)
            needle.materials = [sMat]
            let nn = SCNNode(geometry: needle)
            nn.position = SCNVector3(0, -0.18, 0.11)
            nn.eulerAngles = SCNVector3(0, 0, -0.35)
            root.addChildNode(nn)
        }

        return root
    }
}

/// 共享离屏缩略图缓存器（展柜网格只用单次离屏 SCNRenderer 出图，120Hz 零卡顿零爆显存）
@MainActor
final class Collectible3DSnapshotCache {
    static let shared = Collectible3DSnapshotCache()
    private var cache: [String: UIImage] = [:]

    func thumbnail(for spec: EcoCollectibleSpec, isDark: Bool, unlocked: Bool) -> UIImage {
        let key = "\(spec.id)_\(isDark ? "d" : "l")_\(unlocked ? "u" : "k")"
        if let existing = cache[key] {
            return existing
        }
        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = Collectible3DArtifactFactory.makeScene(
            for: spec,
            isDark: isDark,
            unlocked: unlocked,
            interactive: false
        )
        renderer.autoenablesDefaultLighting = false
        let img = renderer.snapshot(atTime: 0, with: CGSize(width: 240, height: 240), antialiasingMode: .multisampling4X)
        cache[key] = img
        return img
    }
}

/// 展柜网格轻量缩略图视图
struct Collectible3DThumbnailView: View {
    let spec: EcoCollectibleSpec
    let isUnlocked: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let img = Collectible3DSnapshotCache.shared.thumbnail(
            for: spec,
            isDark: colorScheme == .dark,
            unlocked: isUnlocked
        )
        Image(uiImage: img)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
    }
}

/// 详情页大画幅可手指 360° 搓动盘玩的实时 SceneKit 3D 信物舞台
struct InteractiveCollectible3DStage: UIViewRepresentable {
    let spec: EcoCollectibleSpec
    let isUnlocked: Bool
    let isDark: Bool

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling4X
        view.allowsCameraControl = !UISnapshotLaunchConfig.isEnabled
        view.defaultCameraController.interactionMode = .orbitTurntable
        view.defaultCameraController.inertiaEnabled = true
        view.autoenablesDefaultLighting = false
        view.isPlaying = !UISnapshotLaunchConfig.isEnabled
        view.scene = Collectible3DArtifactFactory.makeScene(
            for: spec,
            isDark: isDark,
            unlocked: isUnlocked,
            interactive: true
        )
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        // 藏品详情固定展示单一信物，仅外观变化时刷新
    }
}
