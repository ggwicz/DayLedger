//
//  ScreenCaptureMonitor.swift
//  Dayflow
//
//  Shared bookkeeping for ScreenCaptureKit traffic (issue #381).
//
//  macOS's permission daemon (tccd) re-checks Dayflow's code signature on
//  every ScreenCaptureKit request. Under a burst of requests it can fail to
//  match the existing grant and show the "would like to record this computer's
//  screen" prompt even though access is on. This type:
//  - tracks whether the screen is locked / asleep / showing the screensaver,
//    so the recorder can skip captures while it is,
//  - counts ScreenCaptureKit requests,
//  - counts failures that happen while the grant looks intact, and notes bursts of
//    SCShareableContent fetches.
//

import AppKit
import CoreGraphics
import Foundation
@preconcurrency import ScreenCaptureKit

final class ScreenCaptureMonitor: @unchecked Sendable {
  static let shared = ScreenCaptureMonitor()

  enum Source: String, CaseIterable {
    case recorderSetup = "recorder_setup"
    case recorderRefresh = "recorder_refresh"
    case recorderCapture = "recorder_capture"
  }

  enum Request {
    case shareableContent
    case screenshot
  }

  // Tunables
  private let failureEventInterval: TimeInterval = 10 * 60
  private let burstWindow: TimeInterval = 60
  private let burstThreshold = 10
  private let burstEventInterval: TimeInterval = 10 * 60

  private let lock = NSLock()
  private var isObserving = false

  // Screen availability (guarded by `lock`)
  private var screenLocked = false
  private var screensaverRunning = false
  private var systemAsleep = false
  private var lastUnlockAt: Date?
  private var lastWakeAt: Date?

  // Counters (guarded by `lock`)
  private var shareableContentCalls = 0
  private var screenshotCalls = 0
  private var failuresWhileGranted = 0

  // Event throttling (guarded by `lock`)
  private var lastFailureEventAt: [Source: Date] = [:]
  private var suppressedFailures: [Source: Int] = [:]
  private var recentContentFetches: [(date: Date, source: Source)] = []
  private var lastBurstEventAt: Date?

  private init() {}

  // MARK: - Screen availability

  /// True while the screen is locked, asleep, or showing the screensaver.
  /// Nothing useful can be captured then, and requests only add tccd load.
  var isCaptureBlocked: Bool {
    lock.withLock { screenLocked || screensaverRunning || systemAsleep }
  }

  /// Registers the lock / sleep / screensaver observers. Safe to call more than once.
  func startObserving() {
    let shouldStart = lock.withLock {
      guard !isObserving else { return false }
      isObserving = true
      return true
    }
    guard shouldStart else { return }

    let workspace = NSWorkspace.shared.notificationCenter
    let distributed = DistributedNotificationCenter.default()

    workspace.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: nil) {
      [weak self] _ in
      self?.update { $0.systemAsleep = true }
    }
    workspace.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: nil) {
      [weak self] _ in
      self?.update {
        $0.systemAsleep = false
        $0.lastWakeAt = Date()
      }
    }
    distributed.addObserver(
      forName: .init("com.apple.screenIsLocked"), object: nil, queue: nil
    ) { [weak self] _ in
      self?.update { $0.screenLocked = true }
    }
    distributed.addObserver(
      forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: nil
    ) { [weak self] _ in
      self?.update {
        $0.screenLocked = false
        $0.lastUnlockAt = Date()
      }
    }
    distributed.addObserver(
      forName: .init("com.apple.screensaver.didstart"), object: nil, queue: nil
    ) { [weak self] _ in
      self?.update { $0.screensaverRunning = true }
    }
    distributed.addObserver(
      forName: .init("com.apple.screensaver.didstop"), object: nil, queue: nil
    ) { [weak self] _ in
      self?.update { $0.screensaverRunning = false }
    }
  }

  /// Runs `change` with `lock` held.
  private func update(_ change: (ScreenCaptureMonitor) -> Void) {
    lock.withLock { change(self) }
  }

  // MARK: - Request counting

  /// Call right before every ScreenCaptureKit request.
  func recordRequest(_ request: Request, source: Source) {
    let now = Date()

    lock.withLock {
      switch request {
      case .screenshot:
        screenshotCalls += 1
      case .shareableContent:
        shareableContentCalls += 1
        recentContentFetches.append((now, source))
        recentContentFetches.removeAll { now.timeIntervalSince($0.date) > burstWindow }

        let canSendBurst =
          lastBurstEventAt.map { now.timeIntervalSince($0) >= burstEventInterval } ?? true
        if recentContentFetches.count >= burstThreshold, canSendBurst {
          lastBurstEventAt = now
        }
      }
    }
  }

  // MARK: - Failure counting

  /// Call when a ScreenCaptureKit request throws. Only failures that happen
  /// while the Screen Recording grant still looks intact are counted: those
  /// are the ones that line up with the spurious system prompt.
  func recordFailure(_ error: Error, source: Source) {
    guard CGPreflightScreenCaptureAccess() else { return }
    // A capture cut off by the screen locking isn't one of those failures.
    guard !isCaptureBlocked else { return }

    let now = Date()

    lock.withLock {
      failuresWhileGranted += 1

      let canSend =
        lastFailureEventAt[source].map { now.timeIntervalSince($0) >= failureEventInterval }
        ?? true
      guard canSend else {
        suppressedFailures[source, default: 0] += 1
        return
      }

      lastFailureEventAt[source] = now
      suppressedFailures[source] = 0
    }
  }

  // MARK: - Counts

  /// Counts since the previous call, then resets them.
  func heartbeatPropertiesAndReset() -> [String: Any] {
    lock.withLock {
      let props: [String: Any] = [
        "sck_shareable_content_calls": shareableContentCalls,
        "sck_screenshot_calls": screenshotCalls,
        "sck_failures_while_granted": failuresWhileGranted,
      ]
      shareableContentCalls = 0
      screenshotCalls = 0
      failuresWhileGranted = 0
      return props
    }
  }
}
