// swift-tools-version: 6.0
import PackageDescription

/// Rig previews and evaluated animation are on in every build.
let animationFeatures: [SwiftSetting] = [
    .define("MOTE3D_EXPERIMENTAL_RIG_TEMPLATE"),
    .define("MOTE3D_EXPERIMENTAL_GENERATED_RIG"),
    .define("MOTE3D_EXPERIMENTAL_FISH_IDLE"),
]

let package = Package(
    name: "Dust3DNative",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "Dust3DKit", targets: ["Dust3DKit"]),
        .library(name: "Dust3DDocument", targets: ["Dust3DDocument"]),
        .library(name: "Dust3DEditorModel", targets: ["Dust3DEditorModel"]),
        .executable(name: "Dust3DViewer", targets: ["Dust3DViewer"]),
        .executable(name: "Dust3DEditor", targets: ["Dust3DEditor"]),
        .executable(name: "Dust3DQuickLookExtension", targets: ["Dust3DQuickLookExtension"]),
        .executable(name: "Dust3DThumbnailExtension", targets: ["Dust3DThumbnailExtension"]),
    ],
    dependencies: [
        .package(
            url: "https://github.com/dalbrecht/dust3d-core.git", revision: "fd8df7f9f7891ed7779a5f4bed09391d83f84af5")
    ],
    targets: [
        .target(name: "Dust3DEditorModel", dependencies: ["Dust3DDocument"], exclude: ["README.md"]),
        .testTarget(name: "Dust3DEditorModelTests", dependencies: ["Dust3DEditorModel", "Dust3DDocument"]),
        .target(
            name: "Dust3DRendering", dependencies: ["Dust3DKit", "Dust3DDocument"], exclude: ["README.md"],
            resources: [
                .copy("Shaders.metal"), .copy("ApplicationLicense.txt"), .copy("ApplicationContributors.txt"),
                .copy("ApplicationSupporters.txt"), .copy("ApplicationAuthors.txt"), .copy("ACKNOWLEDGEMENTS.html"),
                .copy("ApplicationThirdPartyNotices.txt"),
            ]),
        .testTarget(
            name: "Dust3DRenderingTests", dependencies: ["Dust3DRendering", "Dust3DKit", "Dust3DDocument"]),
        .executableTarget(
            name: "Dust3DEditor",
            dependencies: [
                "Dust3DDocument", "Dust3DEditorModel", "Dust3DKit", "Dust3DRendering",
                .product(name: "Dust3DExperimentalAnimation", package: "dust3d-core"),
            ],
            exclude: ["README.md"], swiftSettings: animationFeatures),
        .testTarget(
            name: "Dust3DEditorTests", dependencies: ["Dust3DEditor", "Dust3DDocument"],
            swiftSettings: animationFeatures),
        .target(name: "Dust3DDocument", exclude: ["README.md"]),
        .testTarget(name: "Dust3DDocumentTests", dependencies: ["Dust3DDocument"]),
        .target(
            name: "Dust3DKit",
            dependencies: [
                "Dust3DDocument", .product(name: "Dust3DEngine", package: "dust3d-core"),
                .product(name: "Dust3DWorkerRuntime", package: "dust3d-core"),
            ],
            exclude: ["README.md"], resources: [.copy("RigTemplates")], swiftSettings: animationFeatures),
        .executableTarget(
            name: "Dust3DViewer",
            dependencies: ["Dust3DKit", "Dust3DRendering"], exclude: ["README.md"]
        ),
        .executableTarget(
            name: "Dust3DQuickLookExtension", dependencies: ["Dust3DRendering"], exclude: ["README.md"],
            swiftSettings: [.unsafeFlags(["-parse-as-library", "-application-extension"])],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-e", "-Xlinker", "_NSExtensionMain",
                    "-Xlinker", "-alias", "-Xlinker", "_NSExtensionMain", "-Xlinker", "_Dust3DQuickLookExtension_main",
                ])
            ]),
        .executableTarget(
            name: "Dust3DThumbnailExtension", dependencies: ["Dust3DRendering"], exclude: ["README.md"],
            swiftSettings: [.unsafeFlags(["-parse-as-library", "-application-extension"])],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-e", "-Xlinker", "_NSExtensionMain",
                    "-Xlinker", "-alias", "-Xlinker", "_NSExtensionMain", "-Xlinker", "_Dust3DThumbnailExtension_main",
                ])
            ]),
        .testTarget(name: "Dust3DViewerTests", dependencies: ["Dust3DViewer", "Dust3DKit"]),
        .testTarget(
            name: "Dust3DKitTests",
            dependencies: [
                "Dust3DKit", "Dust3DDocument", "Dust3DEditorModel",
                .product(name: "Dust3DEngine", package: "dust3d-core"),
            ],
            resources: [.copy("Fixtures")], swiftSettings: animationFeatures
        ),
    ],
    cxxLanguageStandard: .cxx17
)
