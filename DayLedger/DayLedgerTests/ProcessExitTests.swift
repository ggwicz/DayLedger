import XCTest

@testable import DayLedger

final class ProcessExitTests: XCTestCase {
  private static let runCount = 240
  private static let concurrentRuns = 6
  private static let secondsUntilMissed: TimeInterval = 10

  private var directory: URL!
  private var runner: ChatCLIProcessRunner!

  override func setUpWithError() throws {
    directory = FileManager.default.temporaryDirectory
      .appendingPathComponent("ProcessExitTests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let executableURL = directory.appendingPathComponent("codex")
    let reply = #"{"type":"item.completed","item":{"type":"agent_message","text":"done"}}"#
    try "#!/bin/sh\necho '\(reply)'\n".write(to: executableURL, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes(
      [.posixPermissions: 0o755], ofItemAtPath: executableURL.path)
    runner = ChatCLIProcessRunner(
      codexExecutableResolver: CodexExecutableResolver(
        candidateProvider: { [.init(executableURL: executableURL, source: .path)] },
        versionProbe: { _ in "codex-cli 1.0.0" }))
  }

  override func tearDownWithError() throws {
    try FileManager.default.removeItem(at: directory)
  }

  func testLoginShellCommandsNeverMissAnExit() {
    let finished = countFinishedRuns {
      LoginShellRunner.run("/usr/bin/true", timeout: Self.secondsUntilMissed).exitCode == 0
    }
    XCTAssertEqual(finished, Self.runCount)
  }

  func testSingleReplyRunsNeverMissAnExit() {
    let finished = countFinishedRuns { [runner, directory] in
      let result = try? runner!.run(
        tool: .codex, prompt: "Hello", workingDirectory: directory!,
        timeoutSeconds: Self.secondsUntilMissed)
      return result?.exitCode == 0 && result?.stdout == "done"
    }
    XCTAssertEqual(finished, Self.runCount)
  }

  func testStreamingRunsNeverMissAnExit() async {
    let finished = await withTaskGroup(of: Int.self) { group in
      for _ in 0..<Self.concurrentRuns {
        group.addTask { [runner, directory] in
          var finished = 0
          for _ in 0..<(Self.runCount / Self.concurrentRuns) {
            let didFinish = await Self.streamFinishes(runner: runner!, directory: directory!)
            finished += didFinish ? 1 : 0
          }
          return finished
        }
      }
      return await group.reduce(0, +)
    }
    XCTAssertEqual(finished, Self.runCount)
  }

  func testStuckCommandStillStopsAtItsTimeLimit() {
    let started = Date()
    let result = LoginShellRunner.run("/bin/sleep 30", timeout: 1)
    XCTAssertEqual(result.exitCode, -2)
    XCTAssertLessThan(Date().timeIntervalSince(started), 10)
  }

  private static func streamFinishes(
    runner: ChatCLIProcessRunner, directory: URL
  ) async -> Bool {
    let run = Task {
      var text = ""
      for try await event in runner.runStreaming(
        tool: .codex, prompt: "Hello", workingDirectory: directory)
      {
        if case .textDelta(let chunk) = event { text += chunk }
      }
      try Task.checkCancellation()
      return text == "done"
    }
    let limit = Task {
      try await Task.sleep(nanoseconds: UInt64(secondsUntilMissed * 1_000_000_000))
      run.cancel()
    }
    defer { limit.cancel() }
    return (try? await run.value) ?? false
  }

  private func countFinishedRuns(_ run: @escaping @Sendable () -> Bool) -> Int {
    let slots = DispatchSemaphore(value: Self.concurrentRuns)
    let group = DispatchGroup()
    let lock = NSLock()
    var finished = 0
    for _ in 0..<Self.runCount {
      slots.wait()
      DispatchQueue.global(qos: .userInteractive).async(group: group) {
        let didFinish = run()
        lock.withLock { finished += didFinish ? 1 : 0 }
        slots.signal()
      }
    }
    group.wait()
    return finished
  }
}
