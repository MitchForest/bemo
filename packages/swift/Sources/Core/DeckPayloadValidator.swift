/// Errors found during payload validation.
public enum PayloadValidationError: Sendable, Equatable {
    case unsupportedVersion(Int)
    case templateEntryTypeMismatch(templateID: String, expected: String, got: String)
    case missingRequiredField(entryID: String, fieldName: String)
    case unknownField(entryID: String, fieldName: String)
    case missingAsset(entryID: String, referencedPath: String)
    case duplicateID(kind: String, id: String)
}

/// Validates a `DeckPayload` for structural integrity.
/// Returns all errors rather than throwing on the first, so the caller can report everything at once.
public enum DeckPayloadValidator {

    public static func validate(_ payload: DeckPayload) -> [PayloadValidationError] {
        var errors: [PayloadValidationError] = []

        // Version check
        if payload.version != 1 {
            errors.append(.unsupportedVersion(payload.version))
        }

        // Template entry type references
        let entryTypeID = payload.entryType.id
        for template in payload.cardTemplates where template.entryTypeID != entryTypeID {
            errors.append(.templateEntryTypeMismatch(
                templateID: template.id,
                expected: entryTypeID,
                got: template.entryTypeID
            ))
        }

        // Duplicate IDs
        var seenTemplateIDs: Set<String> = []
        for template in payload.cardTemplates where !seenTemplateIDs.insert(template.id).inserted {
            errors.append(.duplicateID(kind: "cardTemplate", id: template.id))
        }

        var seenEntryIDs: Set<String> = []
        for entry in payload.entries where !seenEntryIDs.insert(entry.id).inserted {
            errors.append(.duplicateID(kind: "entry", id: entry.id))
        }

        var seenAssetIDs: Set<String> = []
        for asset in payload.assets where !seenAssetIDs.insert(asset.id).inserted {
            errors.append(.duplicateID(kind: "asset", id: asset.id))
        }

        // Field validation per entry
        let fieldNames = Set(payload.entryType.fields.map(\.name))
        let requiredFieldNames = Set(
            payload.entryType.fields
                .filter(\.required)
                .map(\.name)
        )
        let assetPaths = Set(payload.assets.map(\.filename))

        for entry in payload.entries {
            // Unknown fields
            for key in entry.fieldValues.keys where !fieldNames.contains(key) {
                errors.append(.unknownField(entryID: entry.id, fieldName: key))
            }

            // Missing required fields
            for requiredField in requiredFieldNames where entry.fieldValues[requiredField] == nil {
                errors.append(.missingRequiredField(entryID: entry.id, fieldName: requiredField))
            }

            // Asset references
            for (_, value) in entry.fieldValues {
                if let path = assetPath(from: value), !assetPaths.contains(path) {
                    errors.append(.missingAsset(entryID: entry.id, referencedPath: path))
                }
            }
        }

        return errors
    }

    /// Extract the file path from asset-referencing FieldValue cases.
    private static func assetPath(from value: FieldValue) -> String? {
        switch value {
        case let .audioFile(path): path
        case let .audioPassageFile(path): path
        case let .imageFile(path): path
        default: nil
        }
    }
}
