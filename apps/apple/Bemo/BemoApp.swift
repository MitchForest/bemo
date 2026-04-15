import AppFeature
import ComposableArchitecture
import Persistence
import SwiftUI

@main
struct BemoApp: App {
    let store: StoreOf<AppFeature>?
    let bootstrapError: String?

    init() {
        do {
            self.store = try Self.bootstrapStore()
            self.bootstrapError = nil
        } catch {
            self.store = nil
            self.bootstrapError =
                "Bemo couldn't start its local data store. \(error.localizedDescription)"
        }
    }

    var body: some Scene {
        WindowGroup {
            if let store {
                AppView(store: store)
            } else {
                BootstrapErrorView(
                    message: bootstrapError
                        ?? "Bemo couldn't start its local data store."
                )
            }
        }
    }
}

private extension BemoApp {
    static func bootstrapStore() throws -> StoreOf<AppFeature> {
        let container = try ModelContainerSetup.makeContainer()
        let persistence = PersistenceClient.live(container: container)
        let assetStore = AssetStore.live(documentsDirectory: try documentsDirectory())

        return Store(initialState: AppFeature.State()) {
            AppFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.assetStore = assetStore
            $0.deckImport = .live(actor: persistence.actor, assetStore: assetStore)
        }
    }

    static func documentsDirectory() throws -> URL {
        guard let documentsDirectory = FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        ).first else {
            throw CocoaError(.fileNoSuchFile)
        }
        return documentsDirectory
    }
}

private struct BootstrapErrorView: View {
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Couldn't Set Up Bemo")
                .font(.title2.weight(.semibold))
            Text(message)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: 420, alignment: .leading)
        .padding(24)
    }
}
