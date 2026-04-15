/// The atomic content types that entry fields can hold.
public enum FieldType: String, Sendable, Equatable, Hashable, Codable, CaseIterable {
    case text
    case passage
    case richText
    case audio
    case audioPassage
    case image
    case number
    case list
    case `enum`
}
