import AIProvider
import ComposableArchitecture
import Core

/// TCA dependency for on-device LLM text generation.
///
/// Wraps `FoundationModelsProvider` and exposes a simple generation interface
/// that evaluators can use via an injected closure.
public struct LLMClient: Sendable {
    /// Generate text from a system prompt and user prompt.
    /// Throws `EvaluatorError.llmUnavailable` when the model is not present.
    public var generate: @Sendable (_ systemPrompt: String, _ userPrompt: String) async throws -> String

    public init(
        generate: @escaping @Sendable (String, String) async throws -> String
    ) {
        self.generate = generate
    }
}

extension LLMClient {
    /// Live implementation backed by `FoundationModelsProvider`.
    public static let live: LLMClient = {
        let provider = FoundationModelsProvider()
        return LLMClient(
            generate: { systemPrompt, userPrompt in
                do {
                    return try await provider.generate(
                        systemPrompt: systemPrompt,
                        userPrompt: userPrompt
                    )
                } catch let error as AIProviderError {
                    throw mapProviderError(error)
                } catch {
                    throw EvaluatorError.llmFailed(error.localizedDescription)
                }
            }
        )
    }()

    /// Stub that always reports unavailable. Use in tests and on unsupported devices.
    public static let unavailable = LLMClient(
        generate: { _, _ in throw EvaluatorError.llmUnavailable }
    )

    public static func mapProviderError(_ error: AIProviderError) -> EvaluatorError {
        switch error {
        case .unavailable:
            return .llmUnavailable
        case let .generationFailed(message),
             let .composeGradingFailed(message),
             let .semanticMatchFailed(message):
            if message.localizedCaseInsensitiveContains("timeout") {
                return .llmTimeout
            }
            return .llmFailed(message)
        default:
            return .llmFailed(String(describing: error))
        }
    }
}

// MARK: - TCA Dependency

private enum LLMClientKey: DependencyKey {
    static let liveValue = LLMClient.live
    static let testValue = LLMClient.unavailable
}

extension DependencyValues {
    public var llmClient: LLMClient {
        get { self[LLMClientKey.self] }
        set { self[LLMClientKey.self] = newValue }
    }
}
