import AppKit
import Foundation

extension CodexProvider {
  // MARK: - Codex activity cards

  func generateActivityCards(
    observations: [Observation], context: ActivityGenerationContext, batchId: Int64?
  ) async throws -> (cards: [ActivityCardData], log: LLMCall) {
    enum CardParseError: LocalizedError {
      case empty
      case decodeFailure
      case validationFailed(details: String)

      var errorDescription: String? {
        switch self {
        case .empty:
          return String(localized: "No cards returned.")
        case .decodeFailure:
          return String(localized: "Failed to decode cards.")
        case .validationFailed(let details):
          return details
        }
      }
    }

    let callStart = Date()
    let basePrompt = buildCardsPrompt(observations: observations, context: context)
    var actualPromptUsed = basePrompt

    let modelConfiguration = Self.activityCardModelConfiguration()
    var model = modelConfiguration.model
    let effort = modelConfiguration.reasoningEffort

    var lastError: Error?
    var lastRun: ChatCLIRunResult?
    var parsedCards: [ActivityCardData] = []
    var sessionId: String? = nil

    for attempt in 1...3 {
      do {
        let runResult = try await runStreamingAndCollect(
          prompt: actualPromptUsed, model: model, reasoningEffort: effort, sessionId: sessionId)
        let run = runResult.run
        sessionId = runResult.sessionId
        lastRun = run
        let cards = try parseCards(from: run.stdout, stderr: run.stderr)
        guard !cards.isEmpty else { throw CardParseError.empty }

        let normalizedCards = normalizeCards(cards, descriptors: context.categories)
        let (coverageValid, coverageError) = validateTimeCoverage(
          existingCards: context.existingCards, newCards: normalizedCards)
        let (durationValid, durationError) = validateTimeline(normalizedCards)

        if coverageValid && durationValid {
          parsedCards = normalizedCards
          let llmCall = makeLLMCall(
            start: callStart, end: run.finishedAt, input: actualPromptUsed, output: run.stdout)
          return (parsedCards, llmCall)
        }

        // Validation failed - prepare retry with error feedback
        var errorMessages: [String] = []
        if !coverageValid, let coverageError {
          errorMessages.append(coverageError)
        }
        if !durationValid, let durationError {
          errorMessages.append(durationError)
        }
        let combinedError = errorMessages.joined(separator: "\n\n")
        lastError = CardParseError.validationFailed(details: combinedError)
        if sessionId == nil {
          actualPromptUsed =
            basePrompt + "\n\nPREVIOUS ATTEMPT FAILED - CRITICAL REQUIREMENTS NOT MET:\n\n"
            + combinedError
            + "\n\nPlease fix these issues and ensure your output meets all requirements."
        } else {
          actualPromptUsed = buildCardsCorrectionPrompt(validationError: combinedError)
        }
        print(
          "[ChatCLI] generate_cards validation failed (attempt " + String(attempt) + "): "
            + combinedError)
      } catch {
        // A batch stopped for sleep sees the runner's timeout error, not CancellationError.
        if error is CancellationError || Task.isCancelled { throw error }
        if attempt < 3,
          let fallback = Self.availabilityFallback(
            for: model, error: error, stderr: lastRun?.stderr)
        {
          model = fallback
        }
        lastError = error
        print(
          "[ChatCLI] generate_cards attempt " + String(attempt) + " failed: "
            + error.localizedDescription + " — retrying")
        actualPromptUsed = basePrompt
        sessionId = nil
      }
    }

    throw lastError ?? CardParseError.decodeFailure
  }

  static func activityCardModelConfiguration() -> (
    model: String, reasoningEffort: String?
  ) {
    return (model: "gpt-6.1-sol", reasoningEffort: "low")
  }
}
