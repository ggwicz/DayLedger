import XCTest

@testable import DayLedger

final class BrandIdentityTests: XCTestCase {
  private let bundleIdentifier = "com.ggwicz.DayLedger"

  func testBundleIdentifier() {
    XCTAssertEqual(Bundle.main.bundleIdentifier, bundleIdentifier)
  }

  func testApplicationSupportFolderName() {
    XCTAssertEqual(
      StorageManager.shared.recordingsRoot.deletingLastPathComponent().lastPathComponent,
      "DayLedger")
  }

  func testURLSchemeRegistered() throws {
    let types = try XCTUnwrap(
      Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]])
    let schemes = types.flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }
    XCTAssertEqual(schemes, ["dayledger"])
  }

  func testKeychainServicePrefix() throws {
    let source = try repositoryText("DayLedger/DayLedger/Core/Security/KeychainManager.swift")
    XCTAssertTrue(source.contains("servicePrefix = \"com.ggwicz.dayledger.apikeys\""))
    XCTAssertTrue(source.contains("label: \"com.ggwicz.dayledger.keychain\""))
  }

  func testPreferencesDomainMatchesCommandLineTool() throws {
    for path in [
      "tools/dayledger-cli/Sources/dayledger/Categories.swift",
      "tools/dayledger-cli/Sources/dayledger/Bridge.swift",
    ] {
      XCTAssertTrue(try repositoryText(path).contains("\"\(bundleIdentifier)\""), path)
    }
  }

  private func repositoryText(_ path: String, file: StaticString = #filePath) throws -> String {
    let root = URL(fileURLWithPath: "\(file)")
      .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
  }
}
