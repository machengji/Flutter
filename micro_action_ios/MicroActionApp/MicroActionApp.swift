import SwiftUI
import UIKit

@main
struct MicroActionApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var proStore = ProStoreService()
    @State private var showLaunchSplash: Bool
    @State private var splashExitStarted: Bool
    @State private var showWelcomeLetter: Bool
    #if DEBUG
    @State private var snapshotAckToken: String = "0"
    #endif
    @Environment(\.scenePhase) private var scenePhase

    init() {
        #if DEBUG
        if UISnapshotLaunchConfig.isEnabled {
            let scene = UISnapshotLaunchConfig.scene
            _showLaunchSplash = State(initialValue: scene == .launchSplash)
            _splashExitStarted = State(initialValue: scene != .launchSplash)
            _showWelcomeLetter = State(initialValue: scene == .welcomeEnvelope || scene == .welcomeLetter)
        } else {
            _showLaunchSplash = State(initialValue: true)
            _splashExitStarted = State(initialValue: false)
            _showWelcomeLetter = State(initialValue: WelcomeLetterStore.shared.shouldPresentOnLaunch())
        }
        #else
        _showLaunchSplash = State(initialValue: true)
        _splashExitStarted = State(initialValue: false)
        _showWelcomeLetter = State(initialValue: WelcomeLetterStore.shared.shouldPresentOnLaunch())
        #endif
        _ = AppleEcoService.shared
        let scrollEdge = UINavigationBarAppearance()
        scrollEdge.configureWithTransparentBackground()

        let scrolled = UINavigationBarAppearance()
        scrolled.configureWithTransparentBackground()
        scrolled.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterial)
        scrolled.backgroundColor = UIColor { trait in
            if trait.userInterfaceStyle == .dark {
                return UIColor(red: 0.04, green: 0.06, blue: 0.05, alpha: 0.56)
            }
            return UIColor(red: 0.94, green: 0.96, blue: 0.94, alpha: 0.48)
        }
        scrolled.shadowColor = .clear

        UINavigationBar.appearance().standardAppearance = scrolled
        UINavigationBar.appearance().compactAppearance = scrolled
        UINavigationBar.appearance().scrollEdgeAppearance = scrollEdge
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                BotanicalTheme.canvas
                    .ignoresSafeArea()

                MainTabView(
                    showWelcomeLetter: $showWelcomeLetter,
                    isHomeStageRevealed: splashExitStarted && !showWelcomeLetter
                )
                    .environmentObject(appState)
                    .environmentObject(proStore)

                if showLaunchSplash {
                    LaunchSplashOverlay(
                        onWillExit: {
                            splashExitStarted = true
                        },
                        onFinished: {
                            showLaunchSplash = false
                        }
                    )
                    .zIndex(1000)
                }

                #if DEBUG
                if UISnapshotLaunchConfig.isEnabled {
                    VStack(spacing: 0) {
                        HStack(spacing: 2) {
                            Button {
                                guard UISnapshotLaunchConfig.advanceBatchStep() else { return }
                                var tx = Transaction()
                                tx.disablesAnimations = true
                                withTransaction(tx) {
                                    let s = UISnapshotLaunchConfig.scene
                                    showLaunchSplash = (s == .launchSplash)
                                    splashExitStarted = (s != .launchSplash)
                                    showWelcomeLetter = (s == .welcomeEnvelope || s == .welcomeLetter)
                                    appState.applyRuntimeSnapshotRoute()
                                    snapshotAckToken = UISnapshotLaunchConfig.ackToken
                                }
                            } label: {
                                Color.black.opacity(0.005)
                                    .frame(width: 28, height: 16)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("ui_snapshot_advance_btn")

                            Text(snapshotAckToken)
                                .font(.system(size: 1))
                                .opacity(0.01)
                                .allowsHitTesting(false)
                                .accessibilityIdentifier("ui_snapshot_ack_\(snapshotAckToken)")
                        }
                        Spacer()
                    }
                    .ignoresSafeArea()
                    .zIndex(2500)
                }
                #endif
            }
            .preferredColorScheme(appState.appearanceMode.preferredColorScheme)
            .onOpenURL { url in
                #if DEBUG
                if url.scheme == SharedWidgetStore.urlScheme,
                   UISnapshotLaunchConfig.applyRuntimeURL(url) {
                    var tx = Transaction()
                    tx.disablesAnimations = true
                    withTransaction(tx) {
                        let s = UISnapshotLaunchConfig.scene
                        showLaunchSplash = (s == .launchSplash)
                        splashExitStarted = (s != .launchSplash)
                        showWelcomeLetter = (s == .welcomeEnvelope || s == .welcomeLetter)
                        appState.applyRuntimeSnapshotRoute()
                        snapshotAckToken = UISnapshotLaunchConfig.ackToken
                    }
                    return
                }
                #endif
                showLaunchSplash = false
                splashExitStarted = true
                showWelcomeLetter = false
                appState.handleWidgetDeepLink(url, isPro: proStore.isPro)
            }
            .onChange(of: scenePhase) { newPhase in
                if newPhase == .active || newPhase == .inactive || newPhase == .background {
                    appState.syncWidgetSnapshot()
                }
            }
        }
    }
}
