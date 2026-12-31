//
//  DayLedgerApp.swift
//  DayLedger
//

import SwiftUI

struct AppRootView: View {
  @EnvironmentObject private var categoryStore: CategoryStore
  @State private var goalFlowPresentation: DayGoalFlowPresentation? = nil

  var body: some View {
    ZStack {
      MainView(goalFlowPresentation: $goalFlowPresentation)
        .environmentObject(AppState.shared)
        .environmentObject(categoryStore)

      goalFlowOverlay
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  @ViewBuilder
  private var goalFlowOverlay: some View {
    if let goalFlowPresentation {
      DayGoalFlowOverlay(
        presentation: goalFlowPresentation,
        onDismiss: {
          withAnimation(.spring(response: 0.28, dampingFraction: 0.9)) {
            self.goalFlowPresentation = nil
          }
        }
      )
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .ignoresSafeArea()
      .transition(.opacity.combined(with: .scale(scale: 0.985)))
      .zIndex(3)
    }
  }
}

struct DayLedgerApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
  @StateObject private var systemAppearance = SystemAppearanceObserver()
  @AppStorage(DayLedgerAppearance.storageKey) private var appearance: DayLedgerAppearance = .system
  @AppStorage("useBlankUI") private var useBlankUI = false
  // Must be the shared instance: the agent bridge (AgentWriteHandlers) writes to
  // CategoryStore.shared, and a second in-memory copy here would overwrite those
  // edits on the next UI-triggered save.
  @StateObject private var categoryStore = CategoryStore.shared

  init() {
    // Writing to stdout after its reader has gone away (app launched from a
    // terminal or wrapper that exited) raises SIGPIPE and kills the process.
    // Ignore it so the write simply fails with EPIPE instead.
    signal(SIGPIPE, SIG_IGN)
  }

  var body: some Scene {
    Window("DayLedger", id: "main") {
      ZStack {
        AppRootView()
          .environmentObject(categoryStore)
      }
      .background {
        MainWindowRegistrationView()

        DayLedgerWindowBackground()
          .ignoresSafeArea()
          .allowsHitTesting(false)
          .accessibilityHidden(true)
      }
      // Use an explicit scheme even for System; clearing an override can lag until focus changes.
      .preferredColorScheme(appearance.colorScheme(system: systemAppearance.colorScheme))
      .resolveDayLedgerTheme()
      .resolveStylePreview()
      .onAppear {
        NSApp.activate(ignoringOtherApps: true)
        dispatchPendingNotificationNavigation(after: 0.1)
      }
      .onReceive(
        NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
      ) { _ in
        dispatchPendingNotificationNavigation(after: 0.1)
      }
      .onReceive(
        NotificationCenter.default.publisher(for: .pendingNotificationNavigationChanged)
      ) { _ in
        dispatchPendingNotificationNavigation(after: 0.1)
      }
      .frame(minWidth: 900, maxWidth: .infinity, minHeight: 558, maxHeight: .infinity)
    }
    .windowStyle(.hiddenTitleBar)
    .windowResizability(.contentMinSize)
    .defaultSize(width: 1195, height: 675)

    .commands {
      // Remove the "New Window" command if you want a single window app
      CommandGroup(replacing: .newItem) {}
    }
    .defaultSize(width: 1200, height: 800)

  }

  private var hasPendingNotificationNavigation: Bool {
    AppDelegate.pendingNotificationNavigationDestination != nil
  }

  private func dispatchPendingNotificationNavigation(after delay: TimeInterval) {
    guard hasPendingNotificationNavigation else { return }

    DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
      guard let destination = AppDelegate.pendingNotificationNavigationDestination else { return }
      AppDelegate.pendingNotificationNavigationDestination = nil

      switch destination {
      case .daily(let day) where day?.isEmpty == false:
        NotificationCenter.default.post(
          name: .navigateToDaily,
          object: nil,
          userInfo: ["day": day]
        )
      case .daily:
        NotificationCenter.default.post(name: .navigateToDaily, object: nil)
      case .timeline:
        NotificationCenter.default.post(name: .navigateToTimeline, object: nil)
      }
    }
  }
}

// MARK: - Notification Names

extension Notification.Name {
  static let navigateToDaily = Notification.Name("navigateToDaily")
  static let timelineDataUpdated = Notification.Name("timelineDataUpdated")
  static let showTimelineFailureToast = Notification.Name("showTimelineFailureToast")
  static let hideTimelineFailureToast = Notification.Name("hideTimelineFailureToast")
  static let showScreenRecordingPermissionNotice = Notification.Name(
    "showScreenRecordingPermissionNotice")
  static let openProvidersSettings = Notification.Name("openProvidersSettings")
  static let navigateToTimeline = Notification.Name("navigateToTimeline")
  static let pendingNotificationNavigationChanged = Notification.Name(
    "pendingNotificationNavigationChanged")
}

@MainActor
final class MainWindowController {
  static let shared = MainWindowController()

  private var openWindowAction: OpenWindowAction?
  private var hasPendingOpenRequest = false

  func register(_ openWindowAction: OpenWindowAction) {
    self.openWindowAction = openWindowAction

    if hasPendingOpenRequest {
      hasPendingOpenRequest = false
      openWindowAction(id: "main")
    }
  }

  func showMainWindow() {
    guard let openWindowAction else {
      hasPendingOpenRequest = true
      return
    }

    openWindowAction(id: "main")
  }
}

/// Full-window gradient behind the main app (Figma: dark linear / light radial).
private struct DayLedgerWindowBackground: View {
  @Environment(\.dayLedgerTheme) private var theme

  var body: some View {
    GeometryReader { proxy in
      if theme.isDark {
        Image("DarkWindowBackground")
          .resizable()
          .interpolation(.high)
          .scaledToFill()
          .frame(width: proxy.size.width, height: proxy.size.height)
          .clipped()
      } else {
        LightWindowGradient()
          .frame(width: proxy.size.width, height: proxy.size.height)
      }
    }
  }
}

private struct MainWindowRegistrationView: View {
  @Environment(\.openWindow) private var openWindow

  var body: some View {
    Color.clear
      .frame(width: 0, height: 0)
      .onAppear {
        MainWindowController.shared.register(openWindow)
      }
  }
}
