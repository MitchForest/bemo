/// The supported ways a user can answer a card.
public enum ResponseMode: String, Sendable, Equatable, Hashable, Codable, CaseIterable {
    /// Tap "Got it" / "Missed" — self-graded classic flashcards.
    case recall
    /// Tap one of N options — multiple choice.
    case select
    /// Keyboard input — spelling, short answers, math.
    case type
    /// Apple Pencil on canvas — math work, spelling, diagrams.
    case handwrite
    /// Apple Pencil work area plus a final answer slot — for multi-step math.
    case handwriteWithWork
    /// Microphone — pronunciation, reading aloud, oral recall.
    case speak
    /// Longer text or speech — "Use this word in a sentence."
    case compose
}
