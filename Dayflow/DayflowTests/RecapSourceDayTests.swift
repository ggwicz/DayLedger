import XCTest

@testable import Dayflow

final class RecapSourceDayTests: XCTestCase {
  func testRecapPrefersTheLatestDayThatMeetsTheMinimum() throws {
    let sourceDay = try recapSourceDay(
      minutesByDay: ["2026-06-03": 45, "2026-06-02": 240, "2026-06-01": 300])

    XCTAssertEqual(sourceDay?.dayString, "2026-06-02")
  }

  func testRecapFallsBackToTheLatestDayWithAnyActivity() throws {
    let sourceDay = try recapSourceDay(minutesByDay: ["2026-06-02": 45, "2026-06-01": 90])

    XCTAssertEqual(sourceDay?.dayString, "2026-06-02")
  }

  func testRecapSkipsAnAlreadyUsedDayInBothSearches() throws {
    let preferred = try recapSourceDay(
      minutesByDay: ["2026-06-03": 240, "2026-06-02": 240],
      consumedSourceDays: ["2026-06-03"])
    XCTAssertEqual(preferred?.dayString, "2026-06-02")

    let fallback = try recapSourceDay(
      minutesByDay: ["2026-06-03": 45, "2026-06-02": 30],
      consumedSourceDays: ["2026-06-03"])
    XCTAssertEqual(fallback?.dayString, "2026-06-02")
  }

  func testRecapReturnsNothingWithoutActivity() throws {
    XCTAssertNil(try recapSourceDay(minutesByDay: [:]))
    XCTAssertNil(try recapSourceDay(minutesByDay: ["2026-05-31": 300]))

    let lastDayInWindow = try recapSourceDay(minutesByDay: ["2026-06-01": 300])
    XCTAssertEqual(lastDayInWindow?.dayString, "2026-06-01")
  }

  @MainActor
  func testBriefPrefersThenFallsBack() throws {
    XCTAssertEqual(
      try briefSourceDay(minutesByDay: ["2026-06-03": 45, "2026-06-01": 60, "2026-05-31": 300]),
      "2026-06-01")
    XCTAssertEqual(
      try briefSourceDay(minutesByDay: ["2026-06-02": 0.5, "2026-06-01": 59]), "2026-06-02")
    XCTAssertEqual(try briefSourceDay(minutesByDay: ["2026-05-28": 5]), "2026-05-28")
    XCTAssertNil(try briefSourceDay(minutesByDay: ["2026-05-27": 300]))
  }

  private func recapSourceDay(
    minutesByDay: [String: Int], consumedSourceDays: Set<String> = []
  ) throws -> DailyRecapSourceDayCandidate? {
    DailyRecapSourceDayResolver.sourceDay(
      before: try targetStart(),
      lookbackWindowDays: 3,
      consumedSourceDays: consumedSourceDays,
      hasMinimumActivity: { minutesByDay[$0, default: 0] >= 180 },
      hasAnyActivity: { minutesByDay[$0, default: 0] >= 1 }
    )
  }

  @MainActor
  private func briefSourceDay(minutesByDay: [String: Double]) throws -> String? {
    DailyBriefStore.latestSourceDay(before: try targetStart()) { minutesByDay[$0, default: 0] }
  }

  private func targetStart() throws -> Date {
    let midnight = try XCTUnwrap(DateFormatter.yyyyMMdd.date(from: "2026-06-04"))
    return try XCTUnwrap(
      Calendar.current.date(bySettingHour: 4, minute: 0, second: 0, of: midnight))
  }
}
