import XCTest

@testable import DayLedger

@MainActor
final class PendingNotificationNavigationTests: XCTestCase {
  private var observer: NSObjectProtocol?

  override func tearDown() {
    if let observer {
      NotificationCenter.default.removeObserver(observer)
    }
    observer = nil
    AppDelegate.pendingNotificationNavigationDestination = nil
    super.tearDown()
  }

  func testSettingADestinationPostsTheChange() {
    var postCount = 0
    observeChanges { postCount += 1 }

    AppDelegate.pendingNotificationNavigationDestination = .timeline
    XCTAssertEqual(postCount, 1)

    AppDelegate.pendingNotificationNavigationDestination = nil
  }

  func testClearingTheDestinationPostsNothing() {
    AppDelegate.pendingNotificationNavigationDestination = .timeline
    var postCount = 0
    observeChanges { postCount += 1 }

    AppDelegate.pendingNotificationNavigationDestination = nil
    XCTAssertEqual(postCount, 0)

    AppDelegate.pendingNotificationNavigationDestination = .timeline
    XCTAssertEqual(postCount, 1)

    AppDelegate.pendingNotificationNavigationDestination = nil
  }

  private func observeChanges(_ onChange: @escaping () -> Void) {
    observer = NotificationCenter.default.addObserver(
      forName: .pendingNotificationNavigationChanged, object: nil, queue: nil
    ) { _ in
      onChange()
    }
  }
}
