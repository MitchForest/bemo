import Foundation

/// Speech-specific text normalization applied before fuzzy matching.
///
/// Handles common speech-to-text artifacts: filler words, leading articles,
/// trailing punctuation, and known homophones. Deliberately simple — a lookup
/// table, not NLP.
public enum PhoneticNormalization {

    /// Normalize text that came from speech-to-text before comparison.
    public static func normalize(_ input: String) -> String {
        var text = StringNormalization.normalize(input, options: .withPunctuationStripped)

        text = stripFillerWords(text)
        text = stripLeadingArticles(text)
        text = resolveHomophones(text)

        return text.trimmingCharacters(in: .whitespaces)
    }

    // MARK: - Private

    private static let fillerWords: Set<String> = [
        "um", "uh", "er", "ah", "like", "so", "well", "okay", "ok"
    ]

    /// Remove filler words that speech-to-text sometimes captures.
    private static func stripFillerWords(_ text: String) -> String {
        let words = text.split(separator: " ", omittingEmptySubsequences: true)
        let filtered = words.filter { !fillerWords.contains(String($0)) }
        return filtered.joined(separator: " ")
    }

    /// Strip leading articles when comparing single words.
    /// "the enormous" → "enormous" when the expected answer is one word.
    private static func stripLeadingArticles(_ text: String) -> String {
        let articles: Set<String> = ["the", "a", "an"]
        let words = text.split(separator: " ", omittingEmptySubsequences: true)
        guard words.count > 1, let first = words.first, articles.contains(String(first)) else {
            return text
        }
        return words.dropFirst().joined(separator: " ")
    }

    /// Map common homophones to a canonical form for comparison.
    private static let homophoneMap: [String: String] = [
        "their": "there",
        "they're": "there",
        "your": "you're",
        "its": "it's",
        "to": "too",
        "two": "too",
        "right": "write",
        "no": "know",
        "know": "know",
        "hear": "here",
        "wear": "where",
        "sea": "see",
        "son": "sun",
        "won": "one",
        "would": "wood",
        "flower": "flour",
        "peace": "piece",
        "break": "brake",
        "plain": "plane",
        "wait": "weight",
        "mail": "male",
        "tail": "tale",
        "sale": "sail",
        "pair": "pear",
        "dear": "deer",
        "week": "weak",
        "meat": "meet",
        "steel": "steal",
        "role": "roll"
    ]

    private static func resolveHomophones(_ text: String) -> String {
        let words = text.split(separator: " ", omittingEmptySubsequences: true)
        let resolved = words.map { word -> String in
            let token = String(word)
            return homophoneMap[token] ?? token
        }
        return resolved.joined(separator: " ")
    }
}
