import Foundation

/// Options for normalizing strings before comparison.
public struct NormalizationOptions: Sendable, Equatable {
    public var trimWhitespace: Bool
    public var collapseWhitespace: Bool
    public var lowercased: Bool
    public var stripPunctuation: Bool

    public init(
        trimWhitespace: Bool = true,
        collapseWhitespace: Bool = true,
        lowercased: Bool = true,
        stripPunctuation: Bool = false
    ) {
        self.trimWhitespace = trimWhitespace
        self.collapseWhitespace = collapseWhitespace
        self.lowercased = lowercased
        self.stripPunctuation = stripPunctuation
    }

    public static let `default` = Self()
    public static let withPunctuationStripped = Self(stripPunctuation: true)
}

/// Text normalization for evaluator comparisons.
public enum StringNormalization {
    public static func normalize(_ input: String, options: NormalizationOptions = .default) -> String {
        var result = input

        if options.trimWhitespace {
            result = result.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        if options.collapseWhitespace {
            result = result.replacingOccurrences(
                of: "\\s+",
                with: " ",
                options: .regularExpression
            )
        }

        if options.lowercased {
            result = result.lowercased()
        }

        if options.stripPunctuation {
            result = result.unicodeScalars
                .filter { !CharacterSet.punctuationCharacters.contains($0) }
                .reduce(into: "") { $0.unicodeScalars.append($1) }
        }

        return result
    }
}
