import SwiftUI

/// 原生手感左边缘交互式右滑返回修饰器
/// 仅在手指从最左侧边缘（默认 28pt）向右滑出时触发，绝不与页面内部 ScrollView 垂直滚动或 3D 舞台中间旋转冲突。
struct EdgeSwipeBackModifier: ViewModifier {
    var enabled: Bool = true
    var edgeWidth: CGFloat = 28
    let onDismiss: () -> Void

    @State private var dragOffsetX: CGFloat = 0
    @State private var isTrackingEdgeSwipe: Bool = false
    @State private var hasTriggeredDismiss: Bool = false

    func body(content: Content) -> some View {
        content
            .offset(x: dragOffsetX)
            .shadow(
                color: Color.black.opacity(dragOffsetX > 4 ? 0.16 : 0),
                radius: 16,
                x: -6,
                y: 0
            )
            .simultaneousGesture(
                DragGesture(minimumDistance: 12, coordinateSpace: .global)
                    .onChanged { value in
                        guard enabled, !hasTriggeredDismiss else { return }
                        if !isTrackingEdgeSwipe {
                            guard value.startLocation.x <= edgeWidth else { return }
                            let dx = value.translation.width
                            let dy = value.translation.height
                            guard dx > 10 && abs(dx) > abs(dy) * 1.35 else { return }
                            isTrackingEdgeSwipe = true
                        }
                        let next = max(0, value.translation.width)
                        dragOffsetX = next
                    }
                    .onEnded { value in
                        guard enabled, !hasTriggeredDismiss, isTrackingEdgeSwipe else {
                            if !hasTriggeredDismiss && dragOffsetX != 0 {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
                                    dragOffsetX = 0
                                }
                            }
                            isTrackingEdgeSwipe = false
                            return
                        }
                        let predicted = value.predictedEndTranslation.width
                        let shouldDismiss = dragOffsetX > 88 || predicted > 155
                        isTrackingEdgeSwipe = false
                        if shouldDismiss {
                            hasTriggeredDismiss = true
                            SensoryFeedbackService.shared.lightTap()
                            withAnimation(.easeOut(duration: 0.20)) {
                                dragOffsetX = UIScreen.main.bounds.width
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) {
                                var tx = Transaction()
                                tx.disablesAnimations = true
                                withTransaction(tx) {
                                    onDismiss()
                                }
                            }
                        } else {
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                                dragOffsetX = 0
                            }
                        }
                    }
            )
            .onChange(of: enabled) { isEnabled in
                if isEnabled {
                    hasTriggeredDismiss = false
                    dragOffsetX = 0
                }
            }
    }
}

extension View {
    func edgeSwipeToDismiss(
        enabled: Bool = true,
        edgeWidth: CGFloat = 28,
        onDismiss: @escaping () -> Void
    ) -> some View {
        modifier(EdgeSwipeBackModifier(enabled: enabled, edgeWidth: edgeWidth, onDismiss: onDismiss))
    }
}
