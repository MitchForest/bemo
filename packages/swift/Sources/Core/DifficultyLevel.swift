/// The scaffolded difficulty levels for adaptive retrieval.
/// Cards start at level 1 and promote/demote based on performance.
public enum DifficultyLevel: Int, Sendable, Equatable, Hashable, Codable, CaseIterable, Comparable {
    /// Multiple choice — lowest cognitive demand, high success rate.
    case recognition = 1
    /// Handwrite/type with first-letter hint.
    case cuedRecall = 2
    /// Handwrite/type unaided — full retrieval.
    case freeRecall = 3
    /// Compose (use in sentence, explain) — generative, deepest encoding.
    case productiveUse = 4

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// The response mode appropriate for this difficulty level.
    public var preferredResponseMode: ResponseMode {
        switch self {
        case .recognition: .select
        case .cuedRecall: .type
        case .freeRecall: .handwrite
        case .productiveUse: .compose
        }
    }

    /// Move up one level, capped at `.productiveUse`.
    public var promoted: Self {
        Self(rawValue: min(rawValue + 1, Self.productiveUse.rawValue)) ?? self
    }

    /// Move down one level, floored at `.recognition`.
    public var demoted: Self {
        Self(rawValue: max(rawValue - 1, Self.recognition.rawValue)) ?? self
    }
}
