import XCTest

@testable import DayLedger

final class AgentClientRegistrationTests: XCTestCase {
  private let executableURL = URL(fileURLWithPath: "/tmp/codex")
  private let cliPath = "/Applications/DayLedger.app/Contents/Helpers/dayledger"

  func testCodexIsTheFirstVisibleClient() {
    XCTAssertEqual(AgentClient.allCases.first, .codex)
    XCTAssertEqual(AgentClient.codex.displayName, "Codex")
  }

  func testStatusReportsNotInstalledWithoutAnExecutable() {
    let registration = CodexMCPRegistration(
      cliPath: cliPath,
      resolveExecutable: { nil },
      runCommand: { _, _ in
        XCTFail("The command should not run")
        return self.missingResult
      }
    )

    XCTAssertEqual(registration.status(), .notInstalled)
  }

  func testStatusVerifiesTheExpectedCommandAndArguments() {
    let registration = makeRegistration { arguments in
      XCTAssertEqual(arguments, ["mcp", "get", "dayledger", "--json"])
      return self.connectedResult()
    }

    XCTAssertEqual(registration.status(), .connected)
  }

  func testConnectReenablesADisabledDayLedgerRegistration() {
    var getCount = 0
    var commands: [[String]] = []
    let registration = makeRegistration { arguments in
      commands.append(arguments)
      if arguments == ["mcp", "get", "dayledger", "--json"] {
        getCount += 1
        return getCount == 1 ? self.connectedResult(enabled: false) : self.connectedResult()
      }
      return .init(stdout: "Added global MCP server 'dayledger'.", stderr: "", exitCode: 0)
    }

    XCTAssertEqual(registration.connect(), .connected)
    XCTAssertEqual(
      commands,
      [
        ["mcp", "get", "dayledger", "--json"],
        ["mcp", "add", "dayledger", "--", cliPath, "mcp"],
        ["mcp", "get", "dayledger", "--json"],
      ]
    )
  }

  func testConnectRunsAddThenVerifiesTheResult() {
    var commands: [[String]] = []
    var getCount = 0
    let registration = makeRegistration { arguments in
      commands.append(arguments)
      if arguments == ["mcp", "get", "dayledger", "--json"] {
        getCount += 1
        return getCount == 1 ? self.missingResult : self.connectedResult()
      }
      return .init(stdout: "Added global MCP server 'dayledger'.", stderr: "", exitCode: 0)
    }

    XCTAssertEqual(registration.connect(), .connected)
    XCTAssertEqual(
      commands,
      [
        ["mcp", "get", "dayledger", "--json"],
        ["mcp", "add", "dayledger", "--", cliPath, "mcp"],
        ["mcp", "get", "dayledger", "--json"],
      ]
    )
  }

  func testConnectPreservesAnUnknownExistingRegistration() {
    var commands: [[String]] = []
    let registration = makeRegistration { arguments in
      commands.append(arguments)
      return self.configurationResult(command: "/usr/local/bin/dayledger-wrapper", args: ["serve"])
    }

    XCTAssertEqual(
      registration.connect(),
      .failed("Codex already has a custom MCP server named dayledger. DayLedger left it unchanged.")
    )
    XCTAssertEqual(commands, [["mcp", "get", "dayledger", "--json"]])
  }

  func testConnectRepairsAStaleBundledHelperPath() {
    var getCount = 0
    var commands: [[String]] = []
    let registration = makeRegistration { arguments in
      commands.append(arguments)
      if arguments == ["mcp", "get", "dayledger", "--json"] {
        getCount += 1
        return getCount == 1
          ? self.configurationResult(
            command: "/Applications/Old/DayLedger.app/Contents/Helpers/dayledger",
            args: ["mcp"]
          )
          : self.connectedResult()
      }
      return .init(stdout: "Added global MCP server 'dayledger'.", stderr: "", exitCode: 0)
    }

    XCTAssertEqual(registration.connect(), .connected)
    XCTAssertTrue(commands.contains(["mcp", "add", "dayledger", "--", cliPath, "mcp"]))
  }

  func testDisconnectRunsRemoveThenVerifiesItIsGone() {
    var getCount = 0
    var commands: [[String]] = []
    let registration = makeRegistration { arguments in
      commands.append(arguments)
      if arguments == ["mcp", "get", "dayledger", "--json"] {
        getCount += 1
        return getCount == 1 ? self.connectedResult() : self.missingResult
      }
      return .init(stdout: "Removed global MCP server 'dayledger'.", stderr: "", exitCode: 0)
    }

    XCTAssertEqual(registration.disconnect(), .disconnected)
    XCTAssertEqual(
      commands,
      [
        ["mcp", "get", "dayledger", "--json"],
        ["mcp", "remove", "dayledger"],
        ["mcp", "get", "dayledger", "--json"],
      ]
    )
  }

  func testDisconnectRemovesADisabledDayLedgerRegistration() {
    var getCount = 0
    var commands: [[String]] = []
    let registration = makeRegistration { arguments in
      commands.append(arguments)
      if arguments == ["mcp", "get", "dayledger", "--json"] {
        getCount += 1
        return getCount == 1 ? self.connectedResult(enabled: false) : self.missingResult
      }
      return .init(stdout: "Removed global MCP server 'dayledger'.", stderr: "", exitCode: 0)
    }

    XCTAssertEqual(registration.disconnect(), .disconnected)
    XCTAssertEqual(
      commands,
      [
        ["mcp", "get", "dayledger", "--json"],
        ["mcp", "remove", "dayledger"],
        ["mcp", "get", "dayledger", "--json"],
      ]
    )
  }

  func testConnectSurfacesCodexFailureDetails() {
    let registration = makeRegistration { arguments in
      if arguments == ["mcp", "get", "dayledger", "--json"] {
        return self.missingResult
      }
      return .init(stdout: "", stderr: "permission denied", exitCode: 1)
    }

    XCTAssertEqual(
      registration.connect(),
      .failed("Codex couldn't connect to DayLedger: permission denied")
    )
  }

  private var missingResult: CodexMCPRegistration.CommandResult {
    .init(
      stdout: "",
      stderr: "Error: No MCP server named 'dayledger' found.",
      exitCode: 1
    )
  }

  private func makeRegistration(
    runner: @escaping ([String]) -> CodexMCPRegistration.CommandResult
  ) -> CodexMCPRegistration {
    CodexMCPRegistration(
      cliPath: cliPath,
      resolveExecutable: { self.executableURL },
      runCommand: { url, arguments in
        XCTAssertEqual(url, self.executableURL)
        return runner(arguments)
      }
    )
  }

  private func connectedResult(enabled: Bool = true) -> CodexMCPRegistration.CommandResult {
    configurationResult(command: cliPath, args: ["mcp"], enabled: enabled)
  }

  private func configurationResult(
    command: String,
    args: [String],
    enabled: Bool = true
  ) -> CodexMCPRegistration.CommandResult {
    let configuration: [String: Any] = [
      "name": "dayledger",
      "enabled": enabled,
      "transport": [
        "type": "stdio",
        "command": command,
        "args": args,
      ],
    ]
    let data = try! JSONSerialization.data(withJSONObject: configuration)
    return .init(stdout: String(decoding: data, as: UTF8.self), stderr: "", exitCode: 0)
  }
}
