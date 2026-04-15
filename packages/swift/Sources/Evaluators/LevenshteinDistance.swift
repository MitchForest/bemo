/// Shared Levenshtein distance functions used by FuzzyMatch and SpeechMatch evaluators.
public enum LevenshteinDistance {

    /// Standard dynamic programming Levenshtein distance over unicode scalars.
    public static func distance(_ source: String, _ target: String) -> Int {
        let sourceScalars = Array(source.unicodeScalars)
        let targetScalars = Array(target.unicodeScalars)
        let sourceCount = sourceScalars.count
        let targetCount = targetScalars.count

        if sourceCount == 0 { return targetCount }
        if targetCount == 0 { return sourceCount }

        // Use a single-row DP to save memory.
        var previousRow = Array(0...targetCount)
        var currentRow = [Int](repeating: 0, count: targetCount + 1)

        for row in 1...sourceCount {
            currentRow[0] = row
            for col in 1...targetCount {
                let cost = sourceScalars[row - 1] == targetScalars[col - 1] ? 0 : 1
                currentRow[col] = min(
                    previousRow[col] + 1,       // deletion
                    currentRow[col - 1] + 1,    // insertion
                    previousRow[col - 1] + cost  // substitution
                )
            }
            swap(&previousRow, &currentRow)
        }

        return previousRow[targetCount]
    }

    /// Normalized similarity score (0.0–1.0).
    /// Returns 1.0 for identical strings and when both are empty.
    public static func similarity(_ source: String, _ target: String) -> Double {
        let maxLen = max(source.unicodeScalars.count, target.unicodeScalars.count)
        guard maxLen > 0 else { return 1.0 }
        let dist = distance(source, target)
        return 1.0 - (Double(dist) / Double(maxLen))
    }
}
