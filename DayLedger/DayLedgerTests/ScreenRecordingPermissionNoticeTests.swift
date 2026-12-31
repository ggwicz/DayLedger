import XCTest

@testable import DayLedger

final class ScreenRecordingPermissionNoticeTests: XCTestCase {
  func testNewInstallWithoutAccessShowsTheNotice() {
    XCTAssertTrue(shouldShow(isGranted: false, savedPreference: nil))
  }

  func testRecordingTurnedOffHidesTheNotice() {
    XCTAssertFalse(shouldShow(isGranted: false, savedPreference: false))
  }

  func testGrantedAccessHidesTheNoticeUnlessCaptureKeepsFailing() {
    XCTAssertFalse(shouldShow(isGranted: true, savedPreference: true))
    XCTAssertTrue(shouldShow(isGranted: true, isCaptureFailing: true, savedPreference: true))
  }

  private func shouldShow(
    isGranted: Bool, isCaptureFailing: Bool = false, savedPreference: Bool?
  ) -> Bool {
    ScreenRecordingPermissionNotice.shouldShow(
      isGranted: isGranted, isCaptureFailing: isCaptureFailing,
      savedPreference: savedPreference, isRecording: false)
  }
}
