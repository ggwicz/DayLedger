import XCTest

@testable import DayLedger

final class LLMProviderRoutingTests: XCTestCase {
  private final class RecordingUserDefaults: UserDefaults {
    var writtenKeys: [String] = []
    var ignoredWriteKeys: Set<String> = []

    override func set(_ value: Any?, forKey defaultName: String) {
      writtenKeys.append(defaultName)
      guard !ignoredWriteKeys.contains(defaultName) else { return }
      super.set(value, forKey: defaultName)
    }
  }

  private var suiteNames: [String] = []

  override func tearDown() {
    for suiteName in suiteNames {
      UserDefaults.standard.removePersistentDomain(forName: suiteName)
    }
    suiteNames = []
    super.tearDown()
  }

  func testLoadWithNoSavedRouteSavesAndReturnsGeminiDefault() throws {
    let defaults = try makeDefaults()

    XCTAssertEqual(
      try LLMProviderRoutingStore.load(from: defaults), LLMProviderRouting(primary: .gemini))
    let stored = try XCTUnwrap(defaults.data(forKey: LLMProviderRoutingStore.storageKey))
    XCTAssertEqual(
      try JSONDecoder().decode(LLMProviderRouting.self, from: stored),
      LLMProviderRouting(primary: .gemini))
  }

  func testSavedRouteNamingUnknownProviderThrowsCorruptStoredValue() throws {
    let defaults = try makeDefaults()
    defaults.set(
      Data(#"{"schemaVersion":2,"primary":"removed_provider"}"#.utf8),
      forKey: LLMProviderRoutingStore.storageKey)

    XCTAssertThrowsError(try LLMProviderRoutingStore.load(from: defaults)) { error in
      XCTAssertEqual(error as? LLMProviderRoutingStoreError, .corruptStoredValue)
    }
  }

  func testRoutingWriteFailureLeavesV2AbsentForSafeRetry() throws {
    let defaults = try makeRecordingDefaults()
    defaults.ignoredWriteKeys = [LLMProviderRoutingStore.storageKey]

    XCTAssertThrowsError(try LLMProviderRoutingStore.load(from: defaults))
    XCTAssertNil(defaults.object(forKey: LLMProviderRoutingStore.storageKey))
  }

  func testSaveNormalizesDuplicateSecondaryAndRejectsCorruptStoredRoute() throws {
    let defaults = try makeDefaults()
    try LLMProviderRoutingStore.save(
      LLMProviderRouting(primary: .chatGPT, secondary: .chatGPT),
      to: defaults
    )
    XCTAssertEqual(
      try LLMProviderRoutingStore.load(from: defaults), LLMProviderRouting(primary: .chatGPT))

    defaults.set(Data("not-json".utf8), forKey: LLMProviderRoutingStore.storageKey)
    XCTAssertThrowsError(try LLMProviderRoutingStore.load(from: defaults)) { error in
      XCTAssertEqual(error as? LLMProviderRoutingStoreError, .corruptStoredValue)
    }
  }

  private func makeDefaults() throws -> UserDefaults {
    let suiteName = "LLMProviderRoutingTests.\(UUID().uuidString)"
    suiteNames.append(suiteName)
    return try XCTUnwrap(UserDefaults(suiteName: suiteName))
  }

  private func makeRecordingDefaults() throws -> RecordingUserDefaults {
    let suiteName = "LLMProviderRoutingTests.\(UUID().uuidString)"
    suiteNames.append(suiteName)
    return try XCTUnwrap(RecordingUserDefaults(suiteName: suiteName))
  }
}

final class TimelineProviderStartupSelectionTests: XCTestCase {
  private enum StartupError: Error {
    case unavailable
  }

  func testHealthyPrimaryKeepsConfiguredBackupAvailable() throws {
    let selection = try selectTimelineProviderStartup(
      primary: Result<String, Error>.success("gemini"),
      backup: "claude"
    )

    XCTAssertEqual(selection.baselineContext, "gemini")
    XCTAssertEqual(selection.activeContext, "gemini")
    XCTAssertEqual(selection.fallbackContext, "claude")
    XCTAssertFalse(selection.usedProviderBackup)
    XCTAssertNil(selection.primaryInitializationError)
  }

  func testPrimaryInitializationFailurePinsBatchToBackup() throws {
    let selection = try selectTimelineProviderStartup(
      primary: Result<String, Error>.failure(StartupError.unavailable),
      backup: "claude"
    )

    XCTAssertEqual(selection.baselineContext, "claude")
    XCTAssertEqual(selection.activeContext, "claude")
    XCTAssertNil(selection.fallbackContext)
    XCTAssertTrue(selection.usedProviderBackup)
    XCTAssertNotNil(selection.primaryInitializationError)
  }

  func testPrimaryInitializationFailureWithoutBackupThrowsOriginalError() {
    XCTAssertThrowsError(
      try selectTimelineProviderStartup(
        primary: Result<String, Error>.failure(StartupError.unavailable),
        backup: nil
      )
    ) { error in
      XCTAssertTrue(error is StartupError)
    }
  }
}
