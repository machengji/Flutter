import Foundation
import CoreMotion
import SwiftUI
import UIKit

/// 低功耗陀螺仪姿态倾斜服务（引用计数启停 + 自适应基准姿态归零，确保躺卧/坐姿均以自然握持角为中心）
@MainActor
final class MotionTiltService: ObservableObject {
    static let shared = MotionTiltService()

    /// 归一化横向/纵向微倾斜向量，范围 [-1.0, 1.0]
    @Published private(set) var tilt: CGSize = .zero

    private let motionManager = CMMotionManager()
    private var retainCount: Int = 0
    private var isRunning: Bool = false
    private var hasReferenceAttitude: Bool = false
    private var refPitch: Double = 0
    private var refRoll: Double = 0
    private var smoothX: Double = 0
    private var smoothY: Double = 0
    private var backgroundObserver: NSObjectProtocol?
    private var foregroundObserver: NSObjectProtocol?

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
    }

    func retain() {
        retainCount += 1
        if retainCount == 1 {
            startUpdatesIfAvailable()
        }
    }

    func release() {
        guard retainCount > 0 else { return }
        retainCount -= 1
        if retainCount == 0 {
            pauseUpdates()
            withAnimation(.easeOut(duration: 0.3)) {
                tilt = .zero
            }
        }
    }

    private func resumeIfNeeded() {
        guard retainCount > 0 else { return }
        startUpdatesIfAvailable()
    }

    private func startUpdatesIfAvailable() {
        guard !isRunning, motionManager.isDeviceMotionAvailable else { return }
        hasReferenceAttitude = false
        isRunning = true
        motionManager.deviceMotionUpdateInterval = 1.0 / 30.0
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let motion else { return }
            self.processAttitude(motion.attitude)
        }
    }

    private func pauseUpdates() {
        guard isRunning else { return }
        motionManager.stopDeviceMotionUpdates()
        isRunning = false
        hasReferenceAttitude = false
        smoothX = 0
        smoothY = 0
    }

    private func processAttitude(_ attitude: CMAttitude) {
        if !hasReferenceAttitude {
            refPitch = attitude.pitch
            refRoll = attitude.roll
            hasReferenceAttitude = true
            return
        }

        // 慢速自适应基准角，防止长时间改变姿势导致一直偏移在极限位置
        refPitch = refPitch * 0.985 + attitude.pitch * 0.015
        refRoll = refRoll * 0.985 + attitude.roll * 0.015

        // ±0.35 弧度（约 ±20°）映射到 [-1, 1]
        let maxAngle = 0.35
        let targetX = max(-1.0, min(1.0, (attitude.roll - refRoll) / maxAngle))
        let targetY = max(-1.0, min(1.0, (attitude.pitch - refPitch) / maxAngle))

        smoothX = smoothX * 0.82 + targetX * 0.18
        smoothY = smoothY * 0.82 + targetY * 0.18

        if abs(smoothX - tilt.width) > 0.008 || abs(smoothY - tilt.height) > 0.008 {
            tilt = CGSize(width: smoothX, height: smoothY)
        }
    }
}
