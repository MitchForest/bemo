import ComposableArchitecture
import Foundation
import Persistence

extension AssetStore: DependencyKey {
    public static let liveValue: AssetStore = {
        guard let documentsDirectory = FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        ).first else {
            preconditionFailure("Unable to resolve the app documents directory for AssetStore.")
        }
        return .live(documentsDirectory: documentsDirectory)
    }()

    public static let testValue: AssetStore = .test()
}

extension DependencyValues {
    public var assetStore: AssetStore {
        get { self[AssetStore.self] }
        set { self[AssetStore.self] = newValue }
    }
}
