import Foundation

public enum ReviewAssetKind: Sendable, Equatable {
    case handwritingPNG
    case speech(fileExtension: String)

    var relativeDirectory: String {
        switch self {
        case .handwritingPNG:
            "handwriting"
        case .speech:
            "speech"
        }
    }

    var fileExtension: String {
        switch self {
        case .handwritingPNG:
            "png"
        case let .speech(fileExtension):
            fileExtension
        }
    }
}

/// Manages imported asset files (audio, images) on the local file system.
public struct AssetStore: Sendable {
    /// Copy a source file into the store under the given deck and filename.
    /// Returns the absolute local path of the copied file.
    public var copyAsset: @Sendable (
        _ source: URL,
        _ deckStableID: String,
        _ filename: String
    ) async throws -> String

    /// Write review-generated data and return the relative persisted path.
    public var storeReviewData: @Sendable (
        _ data: Data,
        _ kind: ReviewAssetKind
    ) async throws -> String

    /// Move a review-generated file into the store and return the relative persisted path.
    public var moveReviewFile: @Sendable (
        _ source: URL,
        _ kind: ReviewAssetKind
    ) async throws -> String

    public init(
        copyAsset: @escaping @Sendable (URL, String, String) async throws -> String,
        storeReviewData: @escaping @Sendable (Data, ReviewAssetKind) async throws -> String,
        moveReviewFile: @escaping @Sendable (URL, ReviewAssetKind) async throws -> String
    ) {
        self.copyAsset = copyAsset
        self.storeReviewData = storeReviewData
        self.moveReviewFile = moveReviewFile
    }
}

// MARK: - Live

extension AssetStore {
    /// Create a live asset store backed by the file system.
    public static func live(documentsDirectory: URL) -> AssetStore {
        AssetStore(
            copyAsset: { source, deckStableID, filename in
                let importsDirectory = documentsDirectory.appendingPathComponent("imported-assets", isDirectory: true)
                let deckDir = importsDirectory.appendingPathComponent(deckStableID, isDirectory: true)
                let destination = deckDir.appendingPathComponent(filename)

                let fm = FileManager.default
                try fm.createDirectory(at: deckDir, withIntermediateDirectories: true)

                // Skip copy if file exists and has the same size
                if fm.fileExists(atPath: destination.path) {
                    let sourceAttrs = try fm.attributesOfItem(atPath: source.path)
                    let destAttrs = try fm.attributesOfItem(atPath: destination.path)
                    let sourceSize = sourceAttrs[.size] as? UInt64 ?? 0
                    let destSize = destAttrs[.size] as? UInt64 ?? 0
                    if sourceSize == destSize {
                        return destination.path
                    }
                    try fm.removeItem(at: destination)
                }

                try fm.copyItem(at: source, to: destination)
                return destination.path
            },
            storeReviewData: { data, kind in
                let relativePath = makeRelativeReviewPath(for: kind)
                let destination = documentsDirectory.appendingPathComponent(relativePath)
                let fm = FileManager.default
                try fm.createDirectory(
                    at: destination.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try data.write(to: destination, options: .atomic)
                return relativePath
            },
            moveReviewFile: { source, kind in
                let relativePath = makeRelativeReviewPath(for: kind)
                let destination = documentsDirectory.appendingPathComponent(relativePath)
                let fm = FileManager.default
                try fm.createDirectory(
                    at: destination.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                if fm.fileExists(atPath: destination.path) {
                    try fm.removeItem(at: destination)
                }
                try fm.moveItem(at: source, to: destination)
                return relativePath
            }
        )
    }

    /// Create a test asset store that records paths in memory.
    public static func test() -> AssetStore {
        AssetStore(
            copyAsset: { _, deckStableID, filename in
                "/test/imported-assets/\(deckStableID)/\(filename)"
            },
            storeReviewData: { _, kind in
                makeRelativeReviewPath(for: kind)
            },
            moveReviewFile: { _, kind in
                makeRelativeReviewPath(for: kind)
            }
        )
    }
}

private func makeRelativeReviewPath(for kind: ReviewAssetKind) -> String {
    "\(kind.relativeDirectory)/\(UUID().uuidString).\(kind.fileExtension)"
}
