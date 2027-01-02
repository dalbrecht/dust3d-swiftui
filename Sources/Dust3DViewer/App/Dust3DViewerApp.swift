import AppKit
import Dust3DRendering
import SwiftUI

@main
struct Dust3DViewerApp: App {
    @Environment(\.openWindow) private var openWindow
    private let buildIdentity = RuntimeBuildIdentity.current
    @NSApplicationDelegateAdaptor(ViewerAppDelegate.self) private var appDelegate
    @FocusedValue(\.viewerCancellation) private var cancelOperation
    @FocusedValue(\.viewerPreviewRetryStore) private var retryStore
    @FocusedValue(\.openDocument) private var openDocument
    @FocusedValue(\.viewerPreviewFocus) private var previewFocus
    @FocusedValue(\.viewerStore) private var store

    private var applicationName: String {
        BuildIdentityPresentation.applicationName(
            bundleIdentifier: buildIdentity.launchBundleIdentifier, fallback: "Mote3D Viewer")
    }

    var body: some Scene {
        WindowGroup("Mote3D Viewer") {
            ContentView()
        }
        .defaultSize(width: 1000, height: 720)
        .commands {
            CommandMenu("View") {
                let window = NSApp.keyWindow
                let ownsPreviewWindow: @MainActor () -> Bool = { [weak window] in
                    guard let window, NSApp.keyWindow === window else { return false }
                    return window.attachedSheet == nil && window.sheetParent == nil && NSApp.modalWindow == nil
                }
                let retryPreview = retryStore?.rendererRetryAction(ownsWindow: ownsPreviewWindow)
                Button("Retry Preview") { retryPreview?() }
                    .disabled(retryPreview == nil)
                let retryMaterials = retryStore?.materialRetryAction(ownsWindow: ownsPreviewWindow)
                Button("Retry Materials") { retryMaterials?() }
                    .disabled(retryMaterials == nil)
                Toggle("Wireframe", isOn: store?.wireframeBinding ?? .constant(false))
                    .keyboardShortcut("w", modifiers: [])
                    .disabled(store?.mesh == nil)
                Toggle("Automatic Rotation", isOn: store?.automaticRotationBinding ?? .constant(false))
                    .keyboardShortcut("r", modifiers: [])
                    .disabled(store?.mesh == nil)
                Divider()
                Button("Fit Model") { store?.fitModel() }
                    .keyboardShortcut("0")
                    .disabled(store?.mesh == nil)
                cameraItem("Zoom In", .zoomIn).keyboardShortcut("=")
                cameraItem("Zoom Out", .zoomOut).keyboardShortcut("-")
                Menu("Orbit") {
                    cameraItem("Orbit Left", .orbitLeft)
                    cameraItem("Orbit Right", .orbitRight)
                    cameraItem("Orbit Up", .orbitUp)
                    cameraItem("Orbit Down", .orbitDown)
                }
                Menu("Pan") {
                    cameraItem("Pan Left", .panLeft)
                    cameraItem("Pan Right", .panRight)
                    cameraItem("Pan Up", .panUp)
                    cameraItem("Pan Down", .panDown)
                }

                Button("Focus 3D Preview") { previewFocus?.moveFocus(in: NSApp.keyWindow) }
                    .disabled(previewFocus == nil)
                if let store {
                    Toggle("Model Colors", isOn: store.modelColorsBinding)
                        .disabled(store.mesh == nil)
                } else {
                    Toggle("Model Colors", isOn: .constant(true))
                        .disabled(true)

                }

            }
            CommandGroup(replacing: .appInfo) {
                Button("About \(applicationName)") {
                    ApplicationAboutPanel.show(applicationName: applicationName)
                }
            }
            CommandGroup(after: .help) {
                Button("Build Diagnostics") { openWindow(id: "build-diagnostics") }
                Divider()
                ForEach(ApplicationHelpLink.allCases, id: \.self) { link in
                    Button(link.title) { link.open() }
                }
            }
            CommandGroup(after: .newItem) {
                Button("Open…") {
                    openDocument?()
                }
                .keyboardShortcut("o")
                .disabled(openDocument == nil)
                Button("Cancel Current Operation") { cancelOperation?() }
                    .disabled(cancelOperation == nil)
            }
        }
        Window("Build Diagnostics – \(applicationName)", id: "build-diagnostics") {
            BuildDiagnosticsView(applicationName: applicationName, identity: buildIdentity)
        }
        .defaultSize(width: 660, height: 520)
    }

    private func cameraItem(_ title: LocalizedStringKey, _ action: MeshCameraCommand.Action) -> some View {
        Button(title) { store?.moveCamera(action) }
            .disabled(store?.mesh == nil)
    }
}

@MainActor
final class ViewerAppDelegate: NSObject, NSApplicationDelegate {
    private let buildIdentity = RuntimeBuildIdentity.current

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildIdentity.logStartup(fallbackSubsystem: "com.dalbrecht.mote3d.viewer")
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

}

extension ViewerStore {
    var wireframeBinding: Binding<Bool> {
        Binding(get: { self.isWireframe }, set: { self.setWireframe($0) })
    }

    var automaticRotationBinding: Binding<Bool> {
        Binding(get: { self.automaticallyRotates }, set: { self.setAutomaticallyRotates($0) })
    }

    var modelColorsBinding: Binding<Bool> {
        Binding(get: { self.showsModelColors }, set: { self.setModelColors($0) })

    }
}

private struct ViewerStoreKey: FocusedValueKey {
    typealias Value = ViewerStore
}

private struct OpenDocumentKey: FocusedValueKey {
    typealias Value = () -> Void
}

private struct ViewerCancellationKey: FocusedValueKey {
    typealias Value = () -> Void
}

private struct ViewerPreviewRetryStoreKey: FocusedValueKey {
    typealias Value = ViewerStore
}

private struct ViewerPreviewFocusKey: FocusedValueKey {
    typealias Value = MeshViewportFocus
}

extension FocusedValues {
    var viewerPreviewRetryStore: ViewerStore? {
        get { self[ViewerPreviewRetryStoreKey.self] }
        set { self[ViewerPreviewRetryStoreKey.self] = newValue }
    }

    var viewerCancellation: (() -> Void)? {
        get { self[ViewerCancellationKey.self] }
        set { self[ViewerCancellationKey.self] = newValue }
    }

    var viewerPreviewFocus: MeshViewportFocus? {
        get { self[ViewerPreviewFocusKey.self] }
        set { self[ViewerPreviewFocusKey.self] = newValue }
    }

    var viewerStore: ViewerStore? {
        get { self[ViewerStoreKey.self] }
        set { self[ViewerStoreKey.self] = newValue }

    }

    var openDocument: (() -> Void)? {
        get { self[OpenDocumentKey.self] }
        set { self[OpenDocumentKey.self] = newValue }
    }
}
