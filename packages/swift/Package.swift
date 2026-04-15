// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "bemo",
    platforms: [
        .iOS(.v26),
        .macOS(.v15),
    ],
    products: [
        // Domain
        .library(name: "Core", targets: ["Core"]),
        .library(name: "Models", targets: ["Models"]),
        .library(name: "Persistence", targets: ["Persistence"]),
        .library(name: "Scheduler", targets: ["Scheduler"]),
        .library(name: "Evaluators", targets: ["Evaluators"]),
        .library(name: "AIProvider", targets: ["AIProvider"]),

        // UI
        .library(name: "SharedUI", targets: ["SharedUI"]),

        // Features
        .library(name: "AppFeature", targets: ["AppFeature"]),
    ],
    dependencies: [
        .package(
            url: "https://github.com/pointfreeco/swift-composable-architecture",
            from: "1.17.0"
        ),
    ],
    targets: [
        // MARK: - Domain

        .target(name: "Core"),

        .target(
            name: "Models",
            dependencies: ["Core"]
        ),

        .target(
            name: "Persistence",
            dependencies: ["Core", "Models"]
        ),

        .target(
            name: "Scheduler",
            dependencies: ["Core"]
        ),

        .target(
            name: "Evaluators",
            dependencies: ["Core"]
        ),

        .target(
            name: "AIProvider",
            dependencies: ["Core"]
        ),

        // MARK: - UI

        .target(
            name: "SharedUI",
            dependencies: ["Core"]
        ),

        // MARK: - Features

        .target(
            name: "AppFeature",
            dependencies: [
                "Core",
                "Models",
                "Persistence",
                "Scheduler",
                "Evaluators",
                "AIProvider",
                "SharedUI",
                .product(
                    name: "ComposableArchitecture",
                    package: "swift-composable-architecture"
                ),
            ]
        ),

        // MARK: - Tests

        .testTarget(
            name: "CoreTests",
            dependencies: ["Core"]
        ),

        .testTarget(
            name: "SchedulerTests",
            dependencies: ["Scheduler"]
        ),

        .testTarget(
            name: "EvaluatorsTests",
            dependencies: ["Evaluators"]
        ),

        .testTarget(
            name: "AppFeatureTests",
            dependencies: [
                "AppFeature",
                "Persistence",
                .product(
                    name: "ComposableArchitecture",
                    package: "swift-composable-architecture"
                ),
            ]
        ),

        .testTarget(
            name: "PersistenceTests",
            dependencies: ["Persistence", "Core", "Models"]
        ),
    ]
)
