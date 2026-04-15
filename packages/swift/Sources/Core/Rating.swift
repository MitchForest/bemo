/// FSRS review rating — the user's self-assessment or the evaluator's mapped rating.
public enum Rating: Int, Sendable, Equatable, Hashable, Codable, CaseIterable, Comparable {
    case again = 1
    case hard = 2
    case good = 3
    case easy = 4

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// Map a normalized score (0.0–1.0) to an FSRS rating.
    public static func from(score: Double) -> Self {
        switch score {
        case ..<0.3: .again
        case 0.3..<0.6: .hard
        case 0.6..<0.9: .good
        default: .easy
        }
    }
}
