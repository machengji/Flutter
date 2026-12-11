import SwiftUI
import SceneKit
import UIKit

/// 原生 SceneKit 3D 微缩玻璃生态球（Terrarium）
/// - 单指 360° 顺滑旋转、双指缩放、限定垂直仰角防穿过底座
/// - 依据当前森境群落（6 种）与真实步数（0~180）动态生长三维树干、分层叶冠、五阶生态件与柔光萤火粒子
/// - 浅色模式为晨雾暖阳天光，深色模式为深森月夜青金萤光；截屏模式下锁死清晰黄金 3/4 构图零抖动
struct Terrarium3DSceneView: UIViewRepresentable {
    let speciesIndex: Int
    let visibleLeafCount: Int
    let ecoUnlockedCount: Int
    let isDark: Bool
    var pulseTrigger: Int = 0
    var onTapTerrarium: (() -> Void)? = nil

    func makeCoordinator() -> Coordinator {
        Coordinator(onTapTerrarium: onTapTerrarium)
    }

    func makeUIView(context: Context) -> SCNView {
        let scnView = SCNView()
        scnView.backgroundColor = .clear
        scnView.isOpaque = false
        scnView.antialiasingMode = .multisampling4X
        scnView.allowsCameraControl = !UISnapshotLaunchConfig.isEnabled
        scnView.defaultCameraController.interactionMode = .orbitTurntable
        scnView.defaultCameraController.inertiaEnabled = true
        scnView.defaultCameraController.maximumVerticalAngle = 62
        scnView.defaultCameraController.minimumVerticalAngle = -6
        scnView.autoenablesDefaultLighting = false
        scnView.rendersContinuously = false
        scnView.isPlaying = !UISnapshotLaunchConfig.isEnabled

        let scene = buildScene()
        scnView.scene = scene
        context.coordinator.scene = scene
        context.coordinator.scnView = scnView

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        scnView.addGestureRecognizer(tap)

        rebuildDynamicContent(in: scene)
        applyLightingAndAtmosphere(in: scene)
        context.coordinator.lastState = StateSignature(
            speciesIndex: speciesIndex,
            visibleLeafCount: visibleLeafCount,
            ecoUnlockedCount: ecoUnlockedCount,
            isDark: isDark
        )
        return scnView
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        context.coordinator.onTapTerrarium = onTapTerrarium
        guard let scene = uiView.scene else { return }

        let next = StateSignature(
            speciesIndex: speciesIndex,
            visibleLeafCount: visibleLeafCount,
            ecoUnlockedCount: ecoUnlockedCount,
            isDark: isDark
        )

        if context.coordinator.lastState != next {
            if context.coordinator.lastState?.isDark != isDark {
                applyLightingAndAtmosphere(in: scene)
            }
            rebuildDynamicContent(in: scene)
            context.coordinator.lastState = next
        }

        if context.coordinator.lastPulse != pulseTrigger {
            context.coordinator.lastPulse = pulseTrigger
            triggerGentlePulse(in: scene)
        }
    }

    // MARK: - 场景底座与相机构建

    private func buildScene() -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = UIColor.clear

        // 主视角相机（黄金 3/4 俯仰角）
        let cameraNode = SCNNode()
        cameraNode.name = "mainCamera"
        let camera = SCNCamera()
        camera.fieldOfView = 34
        camera.zNear = 0.1
        camera.zFar = 30
        camera.wantsHDR = true
        camera.bloomIntensity = isDark ? 0.38 : 0.16
        camera.bloomThreshold = 0.72
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 2.35, 6.45)
        cameraNode.look(at: SCNVector3(0, 0.72, 0))
        scene.rootNode.addChildNode(cameraNode)

        // 三点物理光源
        let keyLightNode = SCNNode()
        keyLightNode.name = "keyLight"
        let keyLight = SCNLight()
        keyLight.type = .directional
        keyLight.castsShadow = true
        keyLight.shadowMode = .forward
        keyLight.shadowRadius = 4.5
        keyLight.shadowSampleCount = 8
        keyLightNode.light = keyLight
        keyLightNode.eulerAngles = SCNVector3(-0.78, 0.55, 0)
        scene.rootNode.addChildNode(keyLightNode)

        let fillLightNode = SCNNode()
        fillLightNode.name = "fillLight"
        let fillLight = SCNLight()
        fillLight.type = .directional
        fillLightNode.light = fillLight
        fillLightNode.eulerAngles = SCNVector3(0.22, -1.85, 0)
        scene.rootNode.addChildNode(fillLightNode)

        let ambientNode = SCNNode()
        ambientNode.name = "ambientLight"
        let ambient = SCNLight()
        ambient.type = .ambient
        ambientNode.light = ambient
        scene.rootNode.addChildNode(ambientNode)

        // 静态生态球底座与透明玻璃穹顶容器
        let containerNode = SCNNode()
        containerNode.name = "terrariumShell"
        scene.rootNode.addChildNode(containerNode)

        // 1. 暖胡桃木双层倒角托座
        let woodBase = SCNCylinder(radius: 1.82, height: 0.24)
        woodBase.radialSegmentCount = 64
        let woodMat = SCNMaterial()
        woodMat.lightingModel = .physicallyBased
        woodMat.diffuse.contents = UIColor(red: 0.36, green: 0.23, blue: 0.15, alpha: 1.0)
        woodMat.roughness.contents = 0.42
        woodMat.metalness.contents = 0.05
        woodBase.materials = [woodMat]
        let woodNode = SCNNode(geometry: woodBase)
        woodNode.position = SCNVector3(0, -0.30, 0)
        containerNode.addChildNode(woodNode)

        // 香槟金装饰细环
        let brassRing = SCNTorus(ringRadius: 1.76, pipeRadius: 0.032)
        brassRing.ringSegmentCount = 64
        let brassMat = SCNMaterial()
        brassMat.lightingModel = .physicallyBased
        brassMat.diffuse.contents = UIColor(red: 0.85, green: 0.70, blue: 0.42, alpha: 1.0)
        brassMat.metalness.contents = 0.88
        brassMat.roughness.contents = 0.24
        brassRing.materials = [brassMat]
        let brassNode = SCNNode(geometry: brassRing)
        brassNode.position = SCNVector3(0, -0.175, 0)
        containerNode.addChildNode(brassNode)

        // 2. 分层腐殖土饼
        let soil = SCNCylinder(radius: 1.66, height: 0.20)
        soil.radialSegmentCount = 56
        let soilMat = SCNMaterial()
        soilMat.lightingModel = .physicallyBased
        soilMat.diffuse.contents = UIColor(red: 0.28, green: 0.21, blue: 0.16, alpha: 1.0)
        soilMat.roughness.contents = 0.88
        soil.materials = [soilMat]
        let soilNode = SCNNode(geometry: soil)
        soilNode.position = SCNVector3(0, -0.08, 0)
        containerNode.addChildNode(soilNode)

        // 3. 起伏青苔草坡（压扁球体 + 副坡）
        let mainMoss = SCNSphere(radius: 1.64)
        mainMoss.segmentCount = 48
        let mossMat = SCNMaterial()
        mossMat.lightingModel = .physicallyBased
        mossMat.diffuse.contents = UIColor(red: 0.33, green: 0.56, blue: 0.41, alpha: 1.0)
        mossMat.roughness.contents = 0.82
        mossMat.metalness.contents = 0.02
        mainMoss.materials = [mossMat]
        let mossNode = SCNNode(geometry: mainMoss)
        mossNode.name = "mossFloor"
        mossNode.scale = SCNVector3(1.0, 0.16, 1.0)
        mossNode.position = SCNVector3(0, 0.03, 0)
        containerNode.addChildNode(mossNode)

        // 4. 透明玻璃半球生态穹顶（仅微弱菲涅尔质感，绝不遮挡内部细节）
        let glassSphere = SCNSphere(radius: 1.74)
        glassSphere.segmentCount = 56
        let glassMat = SCNMaterial()
        glassMat.lightingModel = .physicallyBased
        glassMat.diffuse.contents = UIColor(white: 0.96, alpha: 0.085)
        glassMat.specular.contents = UIColor.white
        glassMat.roughness.contents = 0.06
        glassMat.metalness.contents = 0.04
        glassMat.transparency = 0.17
        glassMat.fresnelExponent = 2.6
        glassMat.writesToDepthBuffer = false
        glassMat.isDoubleSided = false
        glassSphere.materials = [glassMat]
        let domeNode = SCNNode(geometry: glassSphere)
        domeNode.scale = SCNVector3(1.0, 1.08, 1.0)
        domeNode.position = SCNVector3(0, 0.86, 0)
        domeNode.renderingOrder = 100
        containerNode.addChildNode(domeNode)

        // 顶部小玻璃手柄珠
        let finial = SCNSphere(radius: 0.12)
        finial.materials = [glassMat]
        let finialNode = SCNNode(geometry: finial)
        finialNode.position = SCNVector3(0, 2.77, 0)
        finialNode.renderingOrder = 101
        containerNode.addChildNode(finialNode)

        // 轻缓漂浮呼吸动画（非静态截屏模式）
        let dynamicRoot = SCNNode()
        dynamicRoot.name = "dynamicGrowthRoot"
        scene.rootNode.addChildNode(dynamicRoot)

        if !UISnapshotLaunchConfig.isEnabled {
            let swayLeft = SCNAction.rotateBy(x: 0, y: 0.18, z: 0, duration: 6.5)
            swayLeft.timingMode = .easeInEaseOut
            let swayRight = SCNAction.rotateBy(x: 0, y: -0.18, z: 0, duration: 6.5)
            swayRight.timingMode = .easeInEaseOut
            dynamicRoot.runAction(.repeatForever(.sequence([swayLeft, swayRight])))
        }

        return scene
    }

    private func applyLightingAndAtmosphere(in scene: SCNScene) {
        if let key = scene.rootNode.childNode(withName: "keyLight", recursively: false)?.light {
            key.color = isDark
                ? UIColor(red: 0.68, green: 0.88, blue: 0.96, alpha: 1.0)
                : UIColor(red: 1.0, green: 0.95, blue: 0.84, alpha: 1.0)
            key.intensity = isDark ? 880 : 1180
        }
        if let fill = scene.rootNode.childNode(withName: "fillLight", recursively: false)?.light {
            fill.color = isDark
                ? UIColor(red: 0.35, green: 0.72, blue: 0.56, alpha: 1.0)
                : UIColor(red: 0.72, green: 0.88, blue: 0.82, alpha: 1.0)
            fill.intensity = isDark ? 420 : 480
        }
        if let amb = scene.rootNode.childNode(withName: "ambientLight", recursively: false)?.light {
            amb.color = isDark
                ? UIColor(red: 0.18, green: 0.30, blue: 0.25, alpha: 1.0)
                : UIColor(red: 0.78, green: 0.83, blue: 0.77, alpha: 1.0)
            amb.intensity = isDark ? 520 : 620
        }
        if let cam = scene.rootNode.childNode(withName: "mainCamera", recursively: false)?.camera {
            cam.bloomIntensity = isDark ? 0.36 : 0.14
        }
    }

    // MARK: - 依据群落、步数与 5 阶生态动态雕塑树与生态件

    private func rebuildDynamicContent(in scene: SCNScene) {
        guard let root = scene.rootNode.childNode(withName: "dynamicGrowthRoot", recursively: false) else { return }
        root.childNodes.forEach { $0.removeFromParentNode() }

        let palette = speciesPalette(speciesIndex)

        // 更新苔藓颜色贴合群落
        if let moss = scene.rootNode.childNode(withName: "mossFloor", recursively: true)?.geometry?.firstMaterial {
            moss.diffuse.contents = palette.mossColor
        }

        let growthRatio = CGFloat(min(180, max(0, visibleLeafCount))) / 180.0
        let treeScale: Float = Float(0.44 + growthRatio * 0.62)

        let treeGroup = SCNNode()
        treeGroup.name = "treeGroup"
        treeGroup.position = SCNVector3(0, 0.14, 0)
        treeGroup.scale = SCNVector3(treeScale, treeScale, treeScale)
        root.addChildNode(treeGroup)

        // 树干材质
        let trunkMat = SCNMaterial()
        trunkMat.lightingModel = .physicallyBased
        trunkMat.diffuse.contents = palette.trunkColor
        trunkMat.roughness.contents = 0.76

        // 主干
        let trunkGeo = SCNCylinder(radius: 0.15, height: 1.38)
        trunkGeo.radialSegmentCount = 20
        trunkGeo.materials = [trunkMat]
        let trunkNode = SCNNode(geometry: trunkGeo)
        trunkNode.position = SCNVector3(0, 0.66, 0)
        treeGroup.addChildNode(trunkNode)

        // 三根自然分枝
        let branchConfigs: [(x: Float, y: Float, z: Float, rx: Float, rz: Float, len: CGFloat)] = [
            (-0.24, 1.08, 0.06, 0.18, 0.62, 0.78),
            (0.26, 1.15, -0.05, -0.15, -0.56, 0.74),
            (0.02, 1.24, 0.22, 0.54, 0.08, 0.68)
        ]
        for b in branchConfigs {
            let geo = SCNCylinder(radius: 0.085, height: b.len)
            geo.radialSegmentCount = 16
            geo.materials = [trunkMat]
            let node = SCNNode(geometry: geo)
            node.position = SCNVector3(b.x, b.y, b.z)
            node.eulerAngles = SCNVector3(b.rx, 0, b.rz)
            treeGroup.addChildNode(node)
        }

        // 多层柔和云朵叶冠（数量和饱满度随步数真正生长，且 0 步时有两片萌芽嫩叶）
        let leafMat = SCNMaterial()
        leafMat.lightingModel = .physicallyBased
        leafMat.diffuse.contents = palette.leafPrimary
        leafMat.roughness.contents = 0.65

        let leafAccentMat = SCNMaterial()
        leafAccentMat.lightingModel = .physicallyBased
        leafAccentMat.diffuse.contents = palette.leafAccent
        leafAccentMat.roughness.contents = 0.60

        if visibleLeafCount == 0 {
            for side in [-1.0 as Float, 1.0 as Float] {
                let sprout = SCNSphere(radius: 0.16)
                sprout.materials = [leafMat]
                let n = SCNNode(geometry: sprout)
                n.scale = SCNVector3(1.2, 0.5, 0.7)
                n.position = SCNVector3(side * 0.20, 1.44, 0)
                n.eulerAngles = SCNVector3(0, 0, side * -0.45)
                treeGroup.addChildNode(n)
            }
        } else {
            let crownClusters: [(x: Float, y: Float, z: Float, r: CGFloat, accent: Bool, threshold: Int)] = [
                (0, 1.68, 0, 0.66, false, 1),
                (-0.56, 1.44, 0.12, 0.50, false, 12),
                (0.58, 1.48, -0.10, 0.50, true, 24),
                (0.05, 1.54, 0.50, 0.44, false, 45),
                (-0.18, 1.88, -0.34, 0.48, true, 72),
                (0.32, 1.94, 0.18, 0.45, false, 105),
                (-0.46, 1.72, -0.22, 0.40, true, 138),
                (0.0, 2.08, -0.02, 0.44, false, 165)
            ]
            for c in crownClusters where visibleLeafCount >= c.threshold {
                let puff = SCNSphere(radius: c.r)
                puff.segmentCount = 24
                puff.materials = [c.accent ? leafAccentMat : leafMat]
                let n = SCNNode(geometry: puff)
                n.scale = SCNVector3(1.06, 0.86, 1.02)
                n.position = SCNVector3(c.x, c.y, c.z)
                treeGroup.addChildNode(n)
            }

            // 按比例散布在树冠表面的小花苞/露珠亮果
            let blossomCount = min(14, max(1, visibleLeafCount / 13))
            let blossomMat = SCNMaterial()
            blossomMat.lightingModel = .physicallyBased
            blossomMat.diffuse.contents = palette.blossomColor
            blossomMat.emission.contents = palette.blossomColor.withAlphaComponent(isDark ? 0.55 : 0.18)
            blossomMat.roughness.contents = 0.25

            for i in 0..<blossomCount {
                let phi = Float(i) * 2.39996
                let radius: Float = 0.54 + Float(i % 3) * 0.14
                let bx = cos(phi) * radius
                let bz = sin(phi) * radius
                let by: Float = 1.48 + Float((i * 7) % 5) * 0.14
                let gem = SCNSphere(radius: 0.065)
                gem.materials = [blossomMat]
                let bNode = SCNNode(geometry: gem)
                bNode.position = SCNVector3(bx, by, bz)
                treeGroup.addChildNode(bNode)
            }
        }

        // 五阶生态件（随真实 ecoUnlockedCount 逐一长入玻璃球内地面）
        if ecoUnlockedCount >= 1 {
            addGlowMushrooms(to: root)
        }
        if ecoUnlockedCount >= 2 {
            addDewLantern(to: root)
        }
        if ecoUnlockedCount >= 3 {
            addLittleBirdSculpture(to: root)
        }
        if ecoUnlockedCount >= 4 {
            addWarmTeaSet(to: root)
        }
        if ecoUnlockedCount >= 5 {
            addCampfireStone(to: root)
        }
    }

    private func addGlowMushrooms(to root: SCNNode) {
        let stemMat = SCNMaterial()
        stemMat.lightingModel = .physicallyBased
        stemMat.diffuse.contents = UIColor(red: 0.94, green: 0.90, blue: 0.82, alpha: 1.0)

        let capMat = SCNMaterial()
        capMat.lightingModel = .physicallyBased
        capMat.diffuse.contents = UIColor(red: 0.82, green: 0.55, blue: 0.42, alpha: 1.0)
        capMat.emission.contents = UIColor(red: 0.96, green: 0.72, blue: 0.45, alpha: isDark ? 0.50 : 0.14)

        let spots: [(Float, Float, Float)] = [(-0.82, 0.16, 0.48), (-0.66, 0.15, 0.62)]
        for (idx, pos) in spots.enumerated() {
            let sScale: Float = idx == 0 ? 1.0 : 0.72
            let stem = SCNCylinder(radius: 0.04 * CGFloat(sScale), height: 0.16 * CGFloat(sScale))
            stem.materials = [stemMat]
            let stemNode = SCNNode(geometry: stem)
            stemNode.position = SCNVector3(pos.0, pos.1, pos.2)
            root.addChildNode(stemNode)

            let cap = SCNSphere(radius: 0.105 * CGFloat(sScale))
            cap.materials = [capMat]
            let capNode = SCNNode(geometry: cap)
            capNode.scale = SCNVector3(1.1, 0.58, 1.1)
            capNode.position = SCNVector3(pos.0, pos.1 + 0.09 * sScale, pos.2)
            root.addChildNode(capNode)
        }
    }

    private func addDewLantern(to root: SCNNode) {
        let lanternMat = SCNMaterial()
        lanternMat.lightingModel = .physicallyBased
        lanternMat.diffuse.contents = UIColor(red: 0.96, green: 0.84, blue: 0.52, alpha: 1.0)
        lanternMat.emission.contents = UIColor(red: 0.98, green: 0.82, blue: 0.42, alpha: isDark ? 0.85 : 0.35)
        lanternMat.roughness.contents = 0.18

        let bulb = SCNSphere(radius: 0.095)
        bulb.materials = [lanternMat]
        let node = SCNNode(geometry: bulb)
        node.position = SCNVector3(0.78, 0.32, 0.44)
        root.addChildNode(node)

        if isDark {
            let light = SCNLight()
            light.type = .omni
            light.color = UIColor(red: 1.0, green: 0.82, blue: 0.48, alpha: 1.0)
            light.intensity = 280
            light.attenuationEndDistance = 2.6
            node.light = light
        }
    }

    private func addLittleBirdSculpture(to root: SCNNode) {
        let bodyMat = SCNMaterial()
        bodyMat.lightingModel = .physicallyBased
        bodyMat.diffuse.contents = UIColor(red: 0.62, green: 0.78, blue: 0.71, alpha: 1.0)
        bodyMat.roughness.contents = 0.32

        let bellyMat = SCNMaterial()
        bellyMat.lightingModel = .physicallyBased
        bellyMat.diffuse.contents = UIColor(red: 0.97, green: 0.93, blue: 0.84, alpha: 1.0)
        bellyMat.roughness.contents = 0.42

        let birdNode = SCNNode()
        birdNode.position = SCNVector3(0.54, 0.28, 0.68)
        birdNode.eulerAngles = SCNVector3(0, -0.45, 0)

        let body = SCNSphere(radius: 0.145)
        body.materials = [bodyMat]
        let bNode = SCNNode(geometry: body)
        bNode.scale = SCNVector3(1.0, 0.92, 1.15)
        birdNode.addChildNode(bNode)

        let belly = SCNSphere(radius: 0.115)
        belly.materials = [bellyMat]
        let bellyNode = SCNNode(geometry: belly)
        bellyNode.position = SCNVector3(0, -0.025, 0.05)
        birdNode.addChildNode(bellyNode)

        // 头顶小嫩叶
        let leafGeo = SCNSphere(radius: 0.055)
        let leafMat = SCNMaterial()
        leafMat.diffuse.contents = UIColor(red: 0.42, green: 0.70, blue: 0.50, alpha: 1.0)
        leafGeo.materials = [leafMat]
        let leafNode = SCNNode(geometry: leafGeo)
        leafNode.scale = SCNVector3(1.4, 0.35, 0.8)
        leafNode.position = SCNVector3(0.02, 0.14, 0)
        leafNode.eulerAngles = SCNVector3(0, 0, -0.3)
        birdNode.addChildNode(leafNode)

        root.addChildNode(birdNode)
    }

    private func addWarmTeaSet(to root: SCNNode) {
        let potMat = SCNMaterial()
        potMat.lightingModel = .physicallyBased
        potMat.diffuse.contents = UIColor(red: 0.70, green: 0.44, blue: 0.31, alpha: 1.0)
        potMat.roughness.contents = 0.35

        let cup = SCNCylinder(radius: 0.095, height: 0.13)
        cup.materials = [potMat]
        let node = SCNNode(geometry: cup)
        node.position = SCNVector3(-0.34, 0.24, 0.84)
        root.addChildNode(node)
    }

    private func addCampfireStone(to root: SCNNode) {
        let stoneMat = SCNMaterial()
        stoneMat.lightingModel = .physicallyBased
        stoneMat.diffuse.contents = UIColor(red: 0.45, green: 0.50, blue: 0.48, alpha: 1.0)
        stoneMat.roughness.contents = 0.78

        for i in 0..<5 {
            let ang = Float(i) * (Float.pi * 2 / 5)
            let s = SCNSphere(radius: 0.065)
            s.materials = [stoneMat]
            let sn = SCNNode(geometry: s)
            sn.scale = SCNVector3(1.15, 0.75, 1.0)
            sn.position = SCNVector3(cos(ang) * 0.15 - 0.62, 0.19, sin(ang) * 0.15 - 0.36)
            root.addChildNode(sn)
        }
    }

    private func triggerGentlePulse(in scene: SCNScene) {
        guard let tree = scene.rootNode.childNode(withName: "treeGroup", recursively: true) else { return }
        let up = SCNAction.scale(by: 1.08, duration: 0.16)
        up.timingMode = .easeOut
        let down = SCNAction.scale(by: 1.0 / 1.08, duration: 0.28)
        down.timingMode = .easeInEaseOut
        tree.runAction(.sequence([up, down]))
    }

    private struct Species3DPalette {
        let trunkColor: UIColor
        let leafPrimary: UIColor
        let leafAccent: UIColor
        let blossomColor: UIColor
        let mossColor: UIColor
    }

    private func speciesPalette(_ index: Int) -> Species3DPalette {
        switch index % 6 {
        case 0: // 古橡翠绿
            return Species3DPalette(
                trunkColor: UIColor(red: 0.43, green: 0.31, blue: 0.22, alpha: 1),
                leafPrimary: UIColor(red: 0.29, green: 0.55, blue: 0.39, alpha: 1),
                leafAccent: UIColor(red: 0.45, green: 0.70, blue: 0.49, alpha: 1),
                blossomColor: UIColor(red: 0.96, green: 0.85, blue: 0.52, alpha: 1),
                mossColor: UIColor(red: 0.32, green: 0.55, blue: 0.39, alpha: 1)
            )
        case 1: // 垂枝樱粉
            return Species3DPalette(
                trunkColor: UIColor(red: 0.38, green: 0.28, blue: 0.26, alpha: 1),
                leafPrimary: UIColor(red: 0.92, green: 0.68, blue: 0.74, alpha: 1),
                leafAccent: UIColor(red: 0.97, green: 0.82, blue: 0.86, alpha: 1),
                blossomColor: UIColor(red: 1.0, green: 0.94, blue: 0.96, alpha: 1),
                mossColor: UIColor(red: 0.42, green: 0.59, blue: 0.44, alpha: 1)
            )
        case 2: // 霜染红枫
            return Species3DPalette(
                trunkColor: UIColor(red: 0.41, green: 0.27, blue: 0.20, alpha: 1),
                leafPrimary: UIColor(red: 0.82, green: 0.41, blue: 0.29, alpha: 1),
                leafAccent: UIColor(red: 0.92, green: 0.65, blue: 0.32, alpha: 1),
                blossomColor: UIColor(red: 0.98, green: 0.83, blue: 0.45, alpha: 1),
                mossColor: UIColor(red: 0.46, green: 0.52, blue: 0.35, alpha: 1)
            )
        case 3: // 静雪冷杉
            return Species3DPalette(
                trunkColor: UIColor(red: 0.34, green: 0.29, blue: 0.26, alpha: 1),
                leafPrimary: UIColor(red: 0.26, green: 0.48, blue: 0.46, alpha: 1),
                leafAccent: UIColor(red: 0.68, green: 0.83, blue: 0.84, alpha: 1),
                blossomColor: UIColor(red: 0.92, green: 0.97, blue: 1.0, alpha: 1),
                mossColor: UIColor(red: 0.36, green: 0.54, blue: 0.52, alpha: 1)
            )
        case 4: // 溪涧翠竹
            return Species3DPalette(
                trunkColor: UIColor(red: 0.40, green: 0.60, blue: 0.42, alpha: 1),
                leafPrimary: UIColor(red: 0.34, green: 0.64, blue: 0.45, alpha: 1),
                leafAccent: UIColor(red: 0.56, green: 0.78, blue: 0.55, alpha: 1),
                blossomColor: UIColor(red: 0.86, green: 0.96, blue: 0.88, alpha: 1),
                mossColor: UIColor(red: 0.31, green: 0.56, blue: 0.44, alpha: 1)
            )
        default: // 暖岸椰影
            return Species3DPalette(
                trunkColor: UIColor(red: 0.52, green: 0.39, blue: 0.27, alpha: 1),
                leafPrimary: UIColor(red: 0.31, green: 0.62, blue: 0.48, alpha: 1),
                leafAccent: UIColor(red: 0.52, green: 0.75, blue: 0.55, alpha: 1),
                blossomColor: UIColor(red: 0.96, green: 0.84, blue: 0.54, alpha: 1),
                mossColor: UIColor(red: 0.44, green: 0.61, blue: 0.43, alpha: 1)
            )
        }
    }

    private struct StateSignature: Equatable {
        let speciesIndex: Int
        let visibleLeafCount: Int
        let ecoUnlockedCount: Int
        let isDark: Bool
    }

    final class Coordinator: NSObject {
        weak var scnView: SCNView?
        var scene: SCNScene?
        var lastState: StateSignature?
        var lastPulse: Int = 0
        var onTapTerrarium: (() -> Void)?

        init(onTapTerrarium: (() -> Void)?) {
            self.onTapTerrarium = onTapTerrarium
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            SensoryFeedbackService.shared.lightTap()
            onTapTerrarium?()
        }
    }
}
