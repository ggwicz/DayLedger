import XCTest

@testable import DayLedger

final class OnboardingStepMigrationTests: XCTestCase {
  private var suiteNames: [String] = []

  override func tearDown() {
    for suiteName in suiteNames {
      UserDefaults.standard.removePersistentDomain(forName: suiteName)
    }
    suiteNames = []
    super.tearDown()
  }

  func testV6ToV7MapsEachRemovedStepToTheNextRemainingStep() {
    XCTAssertEqual(OnboardingStepMigration.migrateV6toV7(0), OnboardingStep.roleSelection.rawValue)
    XCTAssertEqual(OnboardingStepMigration.migrateV6toV7(2), OnboardingStep.llmSelection.rawValue)
  }

  func testV6ToV7ShiftsRemainingSteps() {
    XCTAssertEqual(OnboardingStepMigration.migrateV6toV7(1), OnboardingStep.roleSelection.rawValue)
    XCTAssertEqual(OnboardingStepMigration.migrateV6toV7(3), OnboardingStep.llmSelection.rawValue)
    XCTAssertEqual(OnboardingStepMigration.migrateV6toV7(4), OnboardingStep.llmSetup.rawValue)
    XCTAssertEqual(OnboardingStepMigration.migrateV6toV7(5), OnboardingStep.screen.rawValue)
    XCTAssertEqual(OnboardingStepMigration.migrateV6toV7(6), OnboardingStep.completion.rawValue)
    XCTAssertEqual(OnboardingStepMigration.migrateV6toV7(7), OnboardingStep.completion.rawValue)
    XCTAssertEqual(OnboardingStepMigration.migrateV6toV7(8), OnboardingStep.roleSelection.rawValue)
  }

  func testRestoredStepDefaultsToRoleSelection() throws {
    let defaults = try makeDefaults()
    defaults.set(99, forKey: "onboardingStep")
    defaults.set(
      OnboardingStepMigration.currentVersion, forKey: OnboardingStepMigration.schemaVersionKey)

    XCTAssertEqual(OnboardingStepMigration.restoredStep(defaults: defaults), .roleSelection)
  }

  func testStoredVersion6RunsTheNewStepOnceAndStoresVersion7() throws {
    let defaults = try makeDefaults()
    defaults.set(5, forKey: "onboardingStep")
    defaults.set(6, forKey: OnboardingStepMigration.schemaVersionKey)

    XCTAssertEqual(OnboardingStepMigration.migrateIfNeeded(defaults: defaults), 3)
    XCTAssertEqual(defaults.integer(forKey: OnboardingStepMigration.schemaVersionKey), 7)
    XCTAssertEqual(OnboardingStepMigration.migrateIfNeeded(defaults: defaults), 3)
    XCTAssertEqual(defaults.integer(forKey: "onboardingStep"), 3)
  }

  private func makeDefaults() throws -> UserDefaults {
    let suiteName = "OnboardingStepMigrationTests.\(UUID().uuidString)"
    suiteNames.append(suiteName)
    return try XCTUnwrap(UserDefaults(suiteName: suiteName))
  }
}
