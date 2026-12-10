import SwiftUI
import UIKit

@main
struct MicroActionApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var proStore = ProStoreService()
    @State private var showLaunchSplash: Bool = true
    @State private var showWelcomeLetter: Bool = WelcomeLetterStore.shared.shouldPresentOnLaunch()
    @Environment(\.scenePhase) private var scenePhase

    init() {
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

                MainTabView(showWelcomeLetter: $showWelcomeLetter)
                    .environmentObject(appState)
                    .environmentObject(proStore)

                if showLaunchSplash {
                    LaunchSplashOverlay {
                        showLaunchSplash = false
                    }
                    .zIndex(1000)
                }
            }
            .preferredColorScheme(appState.appearanceMode.preferredColorScheme)
            .onOpenURL { url in
                showLaunchSplash = false
                showWelcomeLetter = false
                appState.handleWidgetDeepLink(url)
            }
            .onChange(of: scenePhase) { newPhase in
                if newPhase == .active || newPhase == .inactive || newPhase == .background {
                    appState.syncWidgetSnapshot()
                }
            }
        }
    }
}
