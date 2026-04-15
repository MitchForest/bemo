import Foundation

/// A typed entry field value.
///
/// This keeps the persistence boundary explicit: callers can see whether a field
/// is text, a number, a file reference, or a list without inferring it from
/// stringly data.
public enum FieldValue: Sendable, Equatable, Hashable, Codable {
    case text(String)
    case passage(String)
    case richText(String)
    case audioFile(path: String)
    case audioPassageFile(path: String)
    case imageFile(path: String)
    case number(Double)
    case list([String])
    case option(String)

    private enum CodingKeys: String, CodingKey {
        case kind
        case stringValue
        case numberValue
        case listValue
    }

    private enum Kind: String, Codable {
        case text
        case passage
        case richText
        case audioFile
        case audioPassageFile
        case imageFile
        case number
        case list
        case option
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try container.decode(Kind.self, forKey: .kind)

        switch kind {
        case .text:
            self = .text(try container.decode(String.self, forKey: .stringValue))
        case .passage:
            self = .passage(try container.decode(String.self, forKey: .stringValue))
        case .richText:
            self = .richText(try container.decode(String.self, forKey: .stringValue))
        case .audioFile:
            self = .audioFile(path: try container.decode(String.self, forKey: .stringValue))
        case .audioPassageFile:
            self = .audioPassageFile(path: try container.decode(String.self, forKey: .stringValue))
        case .imageFile:
            self = .imageFile(path: try container.decode(String.self, forKey: .stringValue))
        case .number:
            self = .number(try container.decode(Double.self, forKey: .numberValue))
        case .list:
            self = .list(try container.decode([String].self, forKey: .listValue))
        case .option:
            self = .option(try container.decode(String.self, forKey: .stringValue))
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        switch self {
        case let .text(value):
            try container.encode(Kind.text, forKey: .kind)
            try container.encode(value, forKey: .stringValue)
        case let .passage(value):
            try container.encode(Kind.passage, forKey: .kind)
            try container.encode(value, forKey: .stringValue)
        case let .richText(value):
            try container.encode(Kind.richText, forKey: .kind)
            try container.encode(value, forKey: .stringValue)
        case let .audioFile(path):
            try container.encode(Kind.audioFile, forKey: .kind)
            try container.encode(path, forKey: .stringValue)
        case let .audioPassageFile(path):
            try container.encode(Kind.audioPassageFile, forKey: .kind)
            try container.encode(path, forKey: .stringValue)
        case let .imageFile(path):
            try container.encode(Kind.imageFile, forKey: .kind)
            try container.encode(path, forKey: .stringValue)
        case let .number(value):
            try container.encode(Kind.number, forKey: .kind)
            try container.encode(value, forKey: .numberValue)
        case let .list(values):
            try container.encode(Kind.list, forKey: .kind)
            try container.encode(values, forKey: .listValue)
        case let .option(value):
            try container.encode(Kind.option, forKey: .kind)
            try container.encode(value, forKey: .stringValue)
        }
    }

    /// A user-facing representation for previews and simple rendering.
    public var displayText: String {
        switch self {
        case let .text(value),
             let .passage(value),
             let .richText(value),
             let .audioFile(path: value),
             let .audioPassageFile(path: value),
             let .imageFile(path: value),
             let .option(value):
            return value
        case let .number(value):
            if value.rounded() == value {
                return String(Int(value))
            }
            return String(value)
        case let .list(values):
            return values.joined(separator: ", ")
        }
    }
}
