import Foundation

final class CodexProvider: AgentCLISupporting {
  var cliTool: ChatCLITool { .codex }
  let runner = ChatCLIProcessRunner()
  let config = ChatCLIConfigManager.shared

  init() {
    config.ensureWorkingDirectory()
  }

  static func availabilityFallback(for model: String, error: Error, stderr: String? = nil)
    -> String?
  {
    let nsError = error as NSError
    let text = [
      error.localizedDescription, stderr ?? "",
      nsError.userInfo["partialStderr"] as? String ?? "",
    ].joined(separator: "\n").lowercased()
    guard
      ![
        "invalid_api_key", "insufficient_quota", "usage limit", "country, region",
        "failed to refresh token",
      ].contains(where: { text.contains($0) })
    else { return nil }
    let pattern =
      #"model_not_found|unsupported_model|unknown model|model not found|\bmodel\b[^\r\n]{0,160}(?:does not exist|not available|not supported|(?:do not|don't|not) have access)"#
    guard text.range(of: pattern, options: .regularExpression) != nil else { return nil }
    switch model {
    case "gpt-6.2-sol": return "gpt-6.1-sol"
    case "gpt-6.1-sol": return "gpt-5.6-sol"
    case "gpt-6-luna": return "gpt-5.6-luna"
    default: return nil
    }
  }
}
