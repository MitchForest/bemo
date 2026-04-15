import Core
import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

/// On-device text generation via Apple Foundation Models (iOS 26+).
///
/// Thin wrapper — owns availability checks and session lifecycle.
/// Prompt construction and response parsing belong in the evaluator layer.
public actor FoundationModelsProvider {

    public init() {}

    /// Generate a text response from a system prompt and user prompt.
    ///
    /// Creates a short-lived session per call to avoid holding model resources.
    /// Single-shot generation only — no streaming, no conversation history.
    public func generate(
        systemPrompt: String,
        userPrompt: String
    ) async throws(AIProviderError) -> String {
        #if canImport(FoundationModels)
        if #available(iOS 26, macOS 26, *) {
            return try await _generate(systemPrompt: systemPrompt, userPrompt: userPrompt)
        }
        #endif
        throw .unavailable
    }
}

// MARK: - Foundation Models implementation (iOS 26+ / macOS 26+)

#if canImport(FoundationModels)

@available(iOS 26, macOS 26, *)
private func _generate(
    systemPrompt: String,
    userPrompt: String
) async throws(AIProviderError) -> String {
    do {
        let session = LanguageModelSession(
            instructions: Instructions(systemPrompt)
        )
        let response = try await session.respond(to: userPrompt)
        return response.content
    } catch let error as AIProviderError {
        throw error
    } catch {
        throw .generationFailed(error.localizedDescription)
    }
}

#endif
