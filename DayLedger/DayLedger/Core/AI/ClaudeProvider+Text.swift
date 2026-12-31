import Foundation

extension ClaudeProvider {
  func generateChatStreaming(prompt: String, sessionId: String? = nil) -> AsyncThrowingStream<
    ChatStreamEvent, Error
  > {
    runner.runStreaming(
      tool: .claude,
      prompt: prompt,
      workingDirectory: config.workingDirectory,
      model: "sonnet",
      reasoningEffort: nil,
      sessionId: sessionId
    )
  }

  func generateTextStreaming(prompt: String) -> AsyncThrowingStream<String, Error> {
    let stream = generateChatStreaming(prompt: prompt)
    return AsyncThrowingStream { continuation in
      Task {
        do {
          for try await event in stream {
            switch event {
            case .textDelta(let chunk):
              continuation.yield(chunk)
            case .error(let message):
              continuation.finish(
                throwing: NSError(
                  domain: "ClaudeProvider",
                  code: -1,
                  userInfo: [NSLocalizedDescriptionKey: message]
                ))
              return
            default:
              break
            }
          }
          continuation.finish()
        } catch {
          continuation.finish(throwing: error)
        }
      }
    }
  }

  func generateText(prompt: String) async throws -> (text: String, log: LLMCall) {
    try await generateText(
      prompt: prompt,
      model: "sonnet",
      reasoningEffort: "high",
      disableTools: false
    )
  }

  func generateText(
    prompt: String,
    model: String,
    reasoningEffort: String? = nil,
    disableTools: Bool = true
  ) async throws -> (text: String, log: LLMCall) {
    let callStart = Date()

    let run = try await Task.detached {
      try self.runAndScrub(
        prompt: prompt,
        model: model,
        reasoningEffort: reasoningEffort,
        disableTools: disableTools
      )
    }.value

    guard run.exitCode == 0 else {
      let errorMessage = run.failureMessage(toolName: "Claude CLI")
      throw NSError(
        domain: "ClaudeProvider", code: Int(run.exitCode),
        userInfo: [NSLocalizedDescriptionKey: errorMessage])
    }

    let thinking = parseThinkingFromStderr(run.stderr)
    let log = makeLLMCall(start: callStart, end: run.finishedAt, input: prompt, output: run.stdout)
    let text = run.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
    if let thinking, !thinking.isEmpty {
      return ("---THINKING---\n\(thinking)\n---END_THINKING---\n\(text)", log)
    }
    return (text, log)
  }
}
