import GRDB
import XCTest

@testable import DayLedger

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

  func testRecapIgnoresFailedProcessingCardsWhenChoosingADay() throws {
    let database = try DatabaseQueue()
    try database.write { db in
      try db.execute(
        sql: """
          CREATE TABLE timeline_cards (
            day TEXT NOT NULL, category TEXT NOT NULL, start_ts INTEGER, end_ts INTEGER,
            is_deleted INTEGER NOT NULL DEFAULT 0
          );
          INSERT INTO timeline_cards (day, category, start_ts, end_ts) VALUES
            ('2026-06-03', 'System', 0, 14400),
            ('2026-06-02', 'System', 0, 3600),
            ('2026-06-02', 'Work', 3600, 4500);
          """)
    }

    let sourceDay = try database.read { db in
      let minutesByDay = try ["2026-06-03", "2026-06-02"].reduce(into: [String: Int]()) {
        $0[$1] = Int(try StorageManager.minutesTracked(forDay: $1, in: db))
      }
      XCTAssertEqual(minutesByDay, ["2026-06-03": 0, "2026-06-02": 15])
      return try recapSourceDay(minutesByDay: minutesByDay)
    }

    XCTAssertEqual(sourceDay?.dayString, "2026-06-02")
  }

  func testRecapPromptLeavesOutFailedProcessingCards() {
    let failed = card(category: "System", title: "Processing failed", start: "9:00 AM")
    let real = card(category: "Work", title: "Shipped the export", start: "10:00 AM")

    let prompt = DailyRecapGenerator.makeLocalPrompt(day: "2026-06-03", cards: [failed, real])

    XCTAssertTrue(prompt.contains("Shipped the export"))
    XCTAssertFalse(prompt.contains("Processing failed"))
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

  private func card(category: String, title: String, start: String) -> TimelineCard {
    TimelineCard(
      recordId: nil,
      batchId: nil,
      startTimestamp: start,
      endTimestamp: "11:00 AM",
      category: category,
      subcategory: "",
      title: title,
      summary: title,
      detailedSummary: "",
      day: "2026-06-03",
      distractions: nil,
      videoSummaryURL: nil,
      otherVideoSummaryURLs: nil,
      appSites: nil
    )
  }

  private func targetStart() throws -> Date {
    let midnight = try XCTUnwrap(DateFormatter.yyyyMMdd.date(from: "2026-06-04"))
    return try XCTUnwrap(
      Calendar.current.date(bySettingHour: 4, minute: 0, second: 0, of: midnight))
  }
}
