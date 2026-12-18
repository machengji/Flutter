import Foundation
import CoreMotion
import SwiftUI
import UIKit

/// 陀螺仪姿态与惯性摇曳统一快照（单一值类型减少 SwiftUI 多属性重绘抖动）
struct MotionSnapshot: Equatable, Sendable {
    /// 归一化相对倾斜向量，范围 [-1.0, 1.0]（width: 左右倾 roll，height: 前后仰 pitch）
    var tilt: CGSize
    /// 二阶阻尼弹簧角速度惯性脉冲，范围 [-1.0, 1.0]（用于驱动嫩叶甩摆、花枝摇曳与小圆雀二次延迟）
    var swayImpulse: CGSize
    /// 供 Metal 光影与高光扫光使用的柔和光源方向向量，范围 [-1.0, 1.0]
    var lightVector: CGSize

    static let zero = MotionSnapshot(tilt: .zero, swayImpulse: .zero, lightVector: .zero)
}

/// 高精度低功耗四元数陀螺仪服务 2.0
/// - 独立 `.userInteractive` 后台队列 60Hz 采样，完全解放主线程
/// - 四元数相对姿态 `qDelta = qRef.inverse * qCurrent`，彻底消除高仰角万向节死锁与 ±π 跳变
/// - 速度感知双速 SLERP 防漂移基准：静置/换姿势慢速归零，主动倾斜赏景保持饱满景深
/// - 硬件 `rotationRate` 驱动二阶阻尼弹簧 `swayImpulse`，输出真实物理二次惯性
@MainActor
final class MotionTiltService: ObservableObject {
    static let shared = MotionTiltService()

    @Published private(set) var snapshot: MotionSnapshot = .zero

    /// 兼容现有读法的只读计算属性
    var tilt: CGSize { snapshot.tilt }
    var swayImpulse: CGSize { snapshot.swayImpulse }
    var lightVector: CGSize { snapshot.lightVector }

    private let motionManager = CMMotionManager()
    private let motionQueue: OperationQueue = {
        let q = OperationQueue()
        q.name = "com.microaction.motion.quaternion"
        q.qualityOfService = .userInteractive
        q.maxConcurrentOperationCount = 1
        return q
    }()

    /// 仅在 `motionQueue` 串行队列内读写的物理滤波内核（零主线程竞争）
    private let processor = QuaternionMotionProcessor()
    /// 合并主线程最新快照（防止主线程短暂繁忙时 60Hz Task 堆积或乱序覆盖）
    private let deliveryBox = LatestSnapshotDeliveryBox()

    private var retainCount: Int = 0
    private var isRunning: Bool = false
    private(set) var isScrollPaused: Bool = false
    private var scrollResumeTask: Task<Void, Never>? = nil
    private var activeScrollResumeTask: Task<Void, Never>? = nil
    private var lastScrollNotifyTime: CFTimeInterval = 0
    private var lastDeliveryTime: CFTimeInterval = 0
    private var backgroundObserver: NSObjectProtocol?
    private var foregroundObserver: NSObjectProtocol?
    private var reduceMotionObserver: NSObjectProtocol?

    private init() {
        backgroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.pauseUpdates()
            }
        }
        foregroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.resumeIfNeeded()
            }
        }
        reduceMotionObserver = NotificationCenter.default.addObserver(
            forName: UIAccessibility.reduceMotionStatusDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleReduceMotionChange()
            }
        }
    }

    private func handleReduceMotionChange() {
        if UIAccessibility.isReduceMotionEnabled {
            pauseUpdates()
            snapshot = .zero
        } else {
            resumeIfNeeded()
        }
    }

    func retain() {
        #if DEBUG
        if UISnapshotLaunchConfig.isEnabled { return }
        #endif
        retainCount += 1
        if retainCount == 1 {
            startUpdatesIfAvailable()
        }
    }

    func release() {
        #if DEBUG
        if UISnapshotLaunchConfig.isEnabled { return }
        #endif
        guard retainCount > 0 else { return }
        retainCount -= 1
        if retainCount == 0 {
            pauseUpdates()
            withAnimation(.easeOut(duration: 0.28)) {
                snapshot = .zero
            }
        }
    }

    /// 滚动期间暂停主线程 30Hz 快照与背景 24fps Canvas 绘制（背景 380ms 恢复，点击防误触 80ms 即刻解锁）
    func notifyScrollActivity(isDraggingOrDecelerating: Bool = true) {
        let now = CACurrentMediaTime()
        if isDraggingOrDecelerating {
            ScrollActivityGuard.shared.setActivelyScrolling(true)
            activeScrollResumeTask?.cancel()
            activeScrollResumeTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 80_000_000)
                guard !Task.isCancelled else { return }
                ScrollActivityGuard.shared.setActivelyScrolling(false)
            }
        }
        if isScrollPaused && (now - lastScrollNotifyTime) < 0.14 {
            return
        }
        lastScrollNotifyTime = now
        setScrollPaused(true)
    }

    func setScrollPaused(_ paused: Bool) {
        scrollResumeTask?.cancel()
        scrollResumeTask = nil
        if paused {
            if !isScrollPaused {
                isScrollPaused = true
                ScrollActivityGuard.shared.setPaused(true)
            }
            scrollResumeTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 380_000_000)
                guard !Task.isCancelled else { return }
                self?.isScrollPaused = false
                ScrollActivityGuard.shared.setPaused(false)
            }
        } else {
            if isScrollPaused {
                isScrollPaused = false
                ScrollActivityGuard.shared.setPaused(false)
            }
            activeScrollResumeTask?.cancel()
            activeScrollResumeTask = nil
            ScrollActivityGuard.shared.setActivelyScrolling(false)
        }
    }

    /// 主动以当前握持姿态重新归零基准中心（例如切页或展开全屏舞台时）
    func recalibrate() {
        let proc = processor
        motionQueue.addOperation {
            proc.requestRecalibrate()
        }
    }

    private func resumeIfNeeded() {
        guard retainCount > 0, !UIAccessibility.isReduceMotionEnabled else { return }
        startUpdatesIfAvailable()
    }

    private func startUpdatesIfAvailable() {
        guard !UIAccessibility.isReduceMotionEnabled else {
            snapshot = .zero
            return
        }
        guard !isRunning, motionManager.isDeviceMotionAvailable else { return }
        isRunning = true
        let proc = processor
        let box = deliveryBox
        box.clear()
        motionQueue.addOperation {
            proc.reset()
        }
        motionManager.deviceMotionUpdateInterval = 1.0 / 30.0
        motionManager.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: motionQueue) { [weak self] motion, _ in
            guard let motion else { return }
            guard let nextSnapshot = proc.process(motion: motion) else { return }
            guard box.storeAndShouldSchedule(nextSnapshot) else { return }
            Task { @MainActor [weak self] in
                guard let latest = box.take() else { return }
                guard let self, self.isRunning, !self.isScrollPaused, !UIAccessibility.isReduceMotionEnabled else { return }
                let now = CACurrentMediaTime()
                guard now - self.lastDeliveryTime >= (1.0 / 32.0) else { return }
                self.lastDeliveryTime = now
                self.snapshot = latest
            }
        }
    }

    private func pauseUpdates() {
        guard isRunning else { return }
        motionManager.stopDeviceMotionUpdates()
        isRunning = false
        deliveryBox.clear()
        let proc = processor
        motionQueue.addOperation {
            proc.reset()
        }
    }
}

/// 线程安全 Latest-Wins 快照合并箱：保证主线程按序且仅消费最新一帧，彻底避免 Task 堆积与乱序
private final class LatestSnapshotDeliveryBox: @unchecked Sendable {
    private let lock = NSLock()
    private var pending: MotionSnapshot? = nil
    private var isScheduled: Bool = false

    func storeAndShouldSchedule(_ snapshot: MotionSnapshot) -> Bool {
        lock.lock()
        pending = snapshot
        let shouldSchedule = !isScheduled
        if shouldSchedule {
            isScheduled = true
        }
        lock.unlock()
        return shouldSchedule
    }

    func take() -> MotionSnapshot? {
        lock.lock()
        let val = pending
        pending = nil
        isScheduled = false
        lock.unlock()
        return val
    }

    func clear() {
        lock.lock()
        pending = nil
        isScheduled = false
        lock.unlock()
    }
}

// MARK: - 后台四元数姿态滤波 + 二阶阻尼弹簧惯性内核

private final class QuaternionMotionProcessor: @unchecked Sendable {
    private struct Quat {
        var x: Double
        var y: Double
        var z: Double
        var w: Double

        static let identity = Quat(x: 0, y: 0, z: 0, w: 1)

        var normalized: Quat {
            let len = sqrt(x * x + y * y + z * z + w * w)
            guard len > 1e-9 else { return .identity }
            return Quat(x: x / len, y: y / len, z: z / len, w: w / len)
        }

        var inverse: Quat {
            // 单位四元数的逆等于共轭
            Quat(x: -x, y: -y, z: -z, w: w)
        }

        static func * (lhs: Quat, rhs: Quat) -> Quat {
            Quat(
                x: lhs.w * rhs.x + lhs.x * rhs.w + lhs.y * rhs.z - lhs.z * rhs.y,
                y: lhs.w * rhs.y - lhs.x * rhs.z + lhs.y * rhs.w + lhs.z * rhs.x,
                z: lhs.w * rhs.z + lhs.x * rhs.y - lhs.y * rhs.x + lhs.z * rhs.w,
                w: lhs.w * rhs.w - lhs.x * rhs.x - lhs.y * rhs.y - lhs.z * rhs.z
            )
        }

        static func slerp(_ from: Quat, _ to: Quat, t: Double) -> Quat {
            var q2 = to
            var dot = from.x * q2.x + from.y * q2.y + from.z * q2.z + from.w * q2.w
            if dot < 0.0 {
                dot = -dot
                q2 = Quat(x: -q2.x, y: -q2.y, z: -q2.z, w: -q2.w)
            }
            if dot > 0.9995 {
                return Quat(
                    x: from.x + t * (q2.x - from.x),
                    y: from.y + t * (q2.y - from.y),
                    z: from.z + t * (q2.z - from.z),
                    w: from.w + t * (q2.w - from.w)
                ).normalized
            }
            let theta0 = acos(min(1.0, max(-1.0, dot)))
            let theta = theta0 * t
            let sinTheta = sin(theta)
            let sinTheta0 = sin(theta0)
            let s0 = cos(theta) - dot * sinTheta / sinTheta0
            let s1 = sinTheta / sinTheta0
            return Quat(
                x: s0 * from.x + s1 * q2.x,
                y: s0 * from.y + s1 * q2.y,
                z: s0 * from.z + s1 * q2.z,
                w: s0 * from.w + s1 * q2.w
            ).normalized
        }
    }

    private var hasReference: Bool = false
    private var qRef: Quat = .identity
    private var lastTimestamp: TimeInterval? = nil

    private var smoothTiltX: Double = 0
    private var smoothTiltY: Double = 0

    // 二阶弹簧状态（位置 + 速度）
    private var springPosX: Double = 0
    private var springVelX: Double = 0
    private var springPosY: Double = 0
    private var springVelY: Double = 0

    private var lastPublished: MotionSnapshot = .zero

    func reset() {
        hasReference = false
        qRef = .identity
        lastTimestamp = nil
        smoothTiltX = 0
        smoothTiltY = 0
        springPosX = 0
        springVelX = 0
        springPosY = 0
        springVelY = 0
        lastPublished = .zero
    }

    func requestRecalibrate() {
        hasReference = false
    }

    func process(motion: CMDeviceMotion) -> MotionSnapshot? {
        let qRaw = motion.attitude.quaternion
        let qCurrent = Quat(x: qRaw.x, y: qRaw.y, z: qRaw.z, w: qRaw.w).normalized

        let now = motion.timestamp
        let dt: Double
        if let prev = lastTimestamp {
            dt = min(0.05, max(0.004, now - prev))
        } else {
            dt = 1.0 / 60.0
        }
        lastTimestamp = now

        if !hasReference {
            qRef = qCurrent
            hasReference = true
            return nil
        }

        // 1. 速度感知双速 SLERP 基准跟踪（防姿势变更卡死在边界，同时保留主动晃动张力）
        let rot = motion.rotationRate
        let rotSpeed = sqrt(rot.x * rot.x + rot.y * rot.y + rot.z * rot.z)
        let driftRate: Double = rotSpeed < 0.28 ? 0.0065 : (rotSpeed < 0.9 ? 0.0020 : 0.0006)
        qRef = Quat.slerp(qRef, qCurrent, t: driftRate * (dt * 60.0))

        // 2. 四元数相对旋转 qDelta = qRef.inverse * qCurrent（全姿态无万向节死锁、无 ±π 翻转）
        var qDelta = (qRef.inverse * qCurrent).normalized
        if qDelta.w < 0 {
            qDelta = Quat(x: -qDelta.x, y: -qDelta.y, z: -qDelta.z, w: -qDelta.w)
        }
        // 在设备局部坐标系中：绕 Y 轴转动对应左右横倾，绕 X 轴转动对应前后俯仰
        let sinHalf = sqrt(qDelta.x * qDelta.x + qDelta.y * qDelta.y + qDelta.z * qDelta.z)
        let deltaPitchRad: Double
        let deltaRollRad: Double
        if sinHalf > 1e-6 {
            let angle = 2.0 * atan2(sinHalf, qDelta.w)
            let scale = angle / sinHalf
            deltaPitchRad = qDelta.x * scale
            deltaRollRad = qDelta.y * scale
        } else {
            deltaPitchRad = 0
            deltaRollRad = 0
        }

        // ±0.38 弧度（约 ±22°）映射至 [-1, 1] 并通过 tanh 曲线柔和限幅
        let maxAngle = 0.38
        let targetX = tanh(deltaRollRad / maxAngle)
        let targetY = tanh(deltaPitchRad / maxAngle)

        // 60Hz 低通平滑
        let lpAlpha = 1.0 - exp(-dt * 11.5)
        smoothTiltX += (targetX - smoothTiltX) * lpAlpha
        smoothTiltY += (targetY - smoothTiltY) * lpAlpha

        // 3. 硬件角速度驱动二阶阻尼弹簧（产生真实物理二次摆动惯性）
        // 刚度 k=26, 阻尼 c=6.8 -> 柔和弹性过冲后迅速回稳
        let stiffness = 26.0
        let damping = 6.8
        let impulseGain = 0.55
        let clampedRotY = max(-4.5, min(4.5, rot.y))
        let clampedRotX = max(-4.5, min(4.5, rot.x))

        let accelX = -stiffness * springPosX - damping * springVelX + clampedRotY * impulseGain
        springVelX += accelX * dt
        springPosX += springVelX * dt

        let accelY = -stiffness * springPosY - damping * springVelY + clampedRotX * impulseGain
        springVelY += accelY * dt
        springPosY += springVelY * dt

        let swayX = max(-1.0, min(1.0, springPosX))
        let swayY = max(-1.0, min(1.0, springPosY))

        // 光源方向：柔和叠加倾斜与轻度惯性
        let lightX = max(-1.0, min(1.0, smoothTiltX * 0.85 + swayX * 0.15))
        let lightY = max(-1.0, min(1.0, smoothTiltY * 0.85 + swayY * 0.15))

        let candidate = MotionSnapshot(
            tilt: CGSize(width: smoothTiltX, height: smoothTiltY),
            swayImpulse: CGSize(width: swayX, height: swayY),
            lightVector: CGSize(width: lightX, height: lightY)
        )

        // 死区抑制（0.004）：静止握持时零无效主线程发布，彻底省电不掉帧
        let tiltDiff = abs(candidate.tilt.width - lastPublished.tilt.width) + abs(candidate.tilt.height - lastPublished.tilt.height)
        let swayDiff = abs(candidate.swayImpulse.width - lastPublished.swayImpulse.width) + abs(candidate.swayImpulse.height - lastPublished.swayImpulse.height)
        if tiltDiff > 0.004 || swayDiff > 0.006 {
            lastPublished = candidate
            return candidate
        }
        return nil
    }
}

/// 供背景 Canvas 单独订阅的极轻量滚动暂停守卫（拆分为背景 380ms 恢复窗 isPaused 与勾选防误触 80ms 恢复窗 isActivelyScrolling）
@MainActor
final class ScrollActivityGuard: ObservableObject {
    static let shared = ScrollActivityGuard()
    @Published private(set) var isPaused: Bool = false
    private(set) var isActivelyScrolling: Bool = false

    func setPaused(_ paused: Bool) {
        if isPaused != paused {
            isPaused = paused
        }
    }

    func setActivelyScrolling(_ scrolling: Bool) {
        isActivelyScrolling = scrolling
    }
}

/// 零视图重建 UIScrollView 滚动侦测探针：直接 KVO 监听宿主 UIScrollView.contentOffset，彻底消除 GeometryReader + PreferenceKey + 父级 @State 触发的慢滑卡顿
struct ScrollMotionPauseProbe: UIViewRepresentable {
    var coordinateSpaceName: String = ""

    func makeUIView(context: Context) -> ProbeUIView {
        let view = ProbeUIView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: ProbeUIView, context: Context) {
        uiView.attachIfNeeded()
    }

    final class ProbeUIView: UIView {
        private var offsetObservation: NSKeyValueObservation?
        private weak var observedScrollView: UIScrollView?
        private var lastY: CGFloat = 0

        override func didMoveToWindow() {
            super.didMoveToWindow()
            attachIfNeeded()
        }

        override func didMoveToSuperview() {
            super.didMoveToSuperview()
            attachIfNeeded()
        }

        func attachIfNeeded() {
            guard window != nil else { return }
            var current: UIView? = superview
            while let v = current {
                if let scroll = v as? UIScrollView {
                    if observedScrollView !== scroll {
                        attach(to: scroll)
                    }
                    return
                }
                current = v.superview
            }
        }

        private func attach(to scrollView: UIScrollView) {
            offsetObservation?.invalidate()
            observedScrollView = scrollView
            lastY = scrollView.contentOffset.y
            offsetObservation = scrollView.observe(\.contentOffset, options: [.new]) { [weak self] sv, _ in
                guard let self else { return }
                let newY = sv.contentOffset.y
                let moved = abs(newY - self.lastY)
                let isActivelyMoving = sv.isDragging || sv.isDecelerating
                if isActivelyMoving || moved >= 3.0 {
                    self.lastY = newY
                    Task { @MainActor in
                        MotionTiltService.shared.notifyScrollActivity(isDraggingOrDecelerating: isActivelyMoving)
                    }
                }
            }
        }

        deinit {
            offsetObservation?.invalidate()
        }
    }
}

extension View {
    @ViewBuilder
    func scrollMotionPauseSupport() -> some View {
        if #available(iOS 18.0, *) {
            self.onScrollPhaseChange { _, newPhase in
                let paused = (newPhase != .idle)
                let activelyScrolling = (newPhase == .interacting || newPhase == .decelerating)
                MotionTiltService.shared.setScrollPaused(paused)
                ScrollActivityGuard.shared.setActivelyScrolling(activelyScrolling)
            }
        } else {
            self
        }
    }
}
