import Foundation

/// Explicit failures when persisted model data does not decode back into the
/// public domain types it claims to store.
public enum ModelDataError: Error, Sendable, Equatable {
    case invalidEnum(model: String, field: String, value: String)
    case invalidJSON(model: String, field: String, description: String)
    case encodingFailed(model: String, field: String, description: String)
}

extension ModelDataError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case let .invalidEnum(model, field, value):
            "\(model).\(field) contains unsupported raw value '\(value)'."
        case let .invalidJSON(model, field, description):
            "\(model).\(field) could not be decoded: \(description)"
        case let .encodingFailed(model, field, description):
            "\(model).\(field) could not be encoded: \(description)"
        }
    }
}

enum ModelDataCodec {
    static func decode<Value: Decodable>(
        _ type: Value.Type,
        from data: Data,
        model: String,
        field: String
    ) throws -> Value {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw ModelDataError.invalidJSON(
                model: model,
                field: field,
                description: String(describing: error)
            )
        }
    }

    static func encode<Value: Encodable>(
        _ value: Value,
        model: String,
        field: String
    ) throws -> Data {
        do {
            return try JSONEncoder().encode(value)
        } catch {
            throw ModelDataError.encodingFailed(
                model: model,
                field: field,
                description: String(describing: error)
            )
        }
    }

    static func decodeEnum<Value: RawRepresentable>(
        _ type: Value.Type,
        rawValue: Value.RawValue,
        model: String,
        field: String
    ) throws -> Value
    where Value.RawValue: CustomStringConvertible {
        guard let value = Value(rawValue: rawValue) else {
            throw ModelDataError.invalidEnum(
                model: model,
                field: field,
                value: rawValue.description
            )
        }
        return value
    }
}
