//
//  AppDelegate.swift
//  Dayflow
//

import AppKit
import Combine
import ScreenCaptureKit
import ServiceManagement

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
  enum PendingNotificationNavigationDestination: Equatable {
    case daily(day: String?)
    case weekly
    case timeline
  }

  // Controls whether the app is allowed to terminate.
  // Default is false so Cmd+Q/Dock/App menu quit will be cancelled
  // and the app will continue running in the background.
  static var allowTermination: Bool = false

  static func permitTermination() {
    allowTermination = true
  }

  // Flag set when app is opened via notification tap
  static var pendingNotificationNavigationDestination: PendingNotificationNavigationDestination? =
    nil
  {
    didSet {
      guard pendingNotificationNavigationDestination != nil else { return }
      NotificationCenter.default.post(name: .pendingNotificationNavigationChanged, object: nil)
    }
  }
  private var statusBar: StatusBarController!
  private var recorder: ScreenRecorder!
  private var powerObserver: NSObjectProtocol?
  private var deepLinkRouter: AppDeepLinkRouter?
  private var pendingDeepLinkURLs: [URL] = []

  override init() {
    // Before any window exists, so no SwiftUI text layer predates it.
    FlippedTextLayerWorkaround.install()
    super.init()
  }

  func applicationDidFinishLaunching(_ note: Notification) {
    // Block termination by default; only specific flows enable it.
    AppDelegate.allowTermination = false
    applySavedDockIconPreference()

    // Read the user's shell environment in the background now, so the first Claude or Codex
    // run doesn't wait on a slow shell.
    Task.detached(priority: .utility) {
      _ = ShellEnvironment.shared.current(trigger: "launch")
    }

    // Agent access: accept CLI/MCP writes if the user enabled edits, and fix
    // any MCP client config whose recorded path went stale (app was moved).
    AgentBridgeServer.shared.startIfEnabled()
    AgentClientRegistration.repairStaleRegistrations()

    statusBar = StatusBarController()
    LaunchAtLoginManager.shared.bootstrapDefaultPreference()
    deepLinkRouter = AppDeepLinkRouter()

    // Check if we've passed the screen recording permission step
    let onboardingStep = OnboardingStepMigration.migrateIfNeeded()
    let didOnboard = UserDefaults.standard.bool(forKey: "didOnboard")

    // People who onboarded before launch at login became the default get it turned on once.
    // New users get it when they finish onboarding instead.
    if didOnboard {
      LaunchAtLoginManager.shared.enableByDefaultIfNeeded(source: "existing_user")
    }

    // Seed recording flag low, then create recorder so the first
    // transition to true will reliably start capture.
    AppState.shared.isRecording = false
    recorder = ScreenRecorder(autoStart: true)

    // Only attempt to start recording if we're past the screen step or fully onboarded.
    if didOnboard || OnboardingStep.hasPassedScreenRecordingStep(rawValue: onboardingStep) {
      // Onboarding complete - enable persistence and restore user preference
      AppState.shared.enablePersistence()

      // Try to start recording, but handle permission failures gracefully
      Task { [weak self] in
        guard let self else { return }
        guard ScreenRecordingPermissionNotice.isGranted else {
          await MainActor.run {
            AppState.shared.setRecording(
              false,
              persistPreference: false
            )
          }
          if didOnboard {
            ScreenRecordingPermissionNotice.post(reason: "launch_preflight_missing")
          }
          self.flushPendingDeepLinks()
          return
        }

        // Permission granted - restore saved preference or default to ON.
        // No extra SCShareableContent probe here: every ScreenCaptureKit call makes
        // macOS re-check the grant (issue #381), and the recorder's own start
        // retries with backoff if capture really can't begin.
        await MainActor.run {
          let savedPref = AppState.shared.getSavedPreference()
          AppState.shared.setRecording(savedPref ?? true)
        }
        self.flushPendingDeepLinks()
      }
    } else {
      // Still in early onboarding, don't enable persistence yet
      // Keep recording off and don't persist this state
      AppState.shared.isRecording = false
      flushPendingDeepLinks()
    }

    // Start the provider-routed analysis background job
    setupTimelineAnalysis()

    // Start inactivity monitoring for idle reset
    InactivityMonitor.shared.start()

    // Start Daily and Weekly notifications and retire legacy Journal reminders
    NotificationService.shared.start()

    // Start daily recap generation scheduler (checks every 5 minutes)
    DailyRecapScheduler.shared.start()

    DailyBriefMenuBarNotice.shared.start()

    powerObserver = NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.willPowerOffNotification,
      object: nil,
      queue: .main
    ) { _ in
      MainActor.assumeIsolated {
        AppDelegate.permitTermination()
      }
    }
  }

  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    if Self.allowTermination {
      return .terminateNow
    }
    // Soft-quit: hide windows and remove Dock icon, but keep status item + background tasks
    NSApp.hide(nil)
    NSApp.setActivationPolicy(.accessory)
    return .terminateCancel
  }

  private func applySavedDockIconPreference() {
    let showDockIcon = UserDefaults.standard.object(forKey: "showDockIcon") as? Bool ?? true
    NSApp.setActivationPolicy(showDockIcon ? .regular : .accessory)
  }

  // Start timeline analysis as a background task
  private func setupTimelineAnalysis() {
    // Perform after a short delay to ensure other initialization completes
    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
      AnalysisManager.shared.startAnalysisJob()
      print("AppDelegate: LLM analysis job started")
      _ = try? LLMProviderRoutingStore.load()
    }
  }

  func application(_ application: NSApplication, open urls: [URL]) {
    if deepLinkRouter == nil {
      pendingDeepLinkURLs.append(contentsOf: urls)
      return
    }

    for url in urls {
      _ = deepLinkRouter?.handle(url)
    }
  }

  func applicationWillTerminate(_ notification: Notification) {
    // Checkpoint WAL to persist any pending database changes before quit
    // Using .truncate to also reset the WAL file for a clean state
    StorageManager.shared.checkpoint(mode: .truncate)

    if let observer = powerObserver {
      NSWorkspace.shared.notificationCenter.removeObserver(observer)
      powerObserver = nil
    }
    DailyRecapScheduler.shared.stop()
  }

  private func flushPendingDeepLinks() {
    guard let router = deepLinkRouter, !pendingDeepLinkURLs.isEmpty else { return }
    let urls = pendingDeepLinkURLs
    pendingDeepLinkURLs.removeAll()
    for url in urls {
      _ = router.handle(url)
    }
  }
}
