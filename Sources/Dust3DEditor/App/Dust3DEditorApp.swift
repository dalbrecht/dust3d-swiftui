import AppKit
import Dust3DEditorModel
import Dust3DRendering
import OSLog
import SwiftUI

struct Dust3DEditorApp: App {
    private let buildIdentity = RuntimeBuildIdentity.current
    @NSApplicationDelegateAdaptor(EditorAppDelegate.self) private var appDelegate
    @State private var pasteboard = EditorPasteboard()
    private let sessionDiagnostics = EditorSessionDiagnostics.shared
    @State private var replayWindows = WorkflowReplayWindows()
    @State private var nativeUndoCommands = NativeUndoCommandState()

    private var applicationName: String {
        BuildIdentityPresentation.applicationName(
            bundleIdentifier: buildIdentity.launchBundleIdentifier, fallback: "Mote3D")
    }

    var body: some Scene {
        DocumentGroup(newDocument: EditorFileDocument()) { file in
            EditorRootView(
                file: file.$document, sourceURL: file.fileURL, diagnostics: sessionDiagnostics,
                claimLaunchNeutralPreview: appDelegate.claimLaunchNeutralPreview,
                claimStartupPaste: appDelegate.claimStartupPaste
            )
            .environment(pasteboard)
            .id(file.document.identity)
        }
        .defaultSize(width: 1300, height: 820)
        .commands {
            EditorCommands(
                applicationName: applicationName, pasteboard: pasteboard, replayWindows: replayWindows,
                nativeUndoCommands: nativeUndoCommands)
        }
        Window("Keyboard Shortcuts", id: "keyboard-shortcuts") {
            KeyboardShortcutHelpView()
        }
        .defaultSize(width: 740, height: 620)
        WindowGroup("Replay Steps", id: "workflow-replay", for: UUID.self) { request in
            WorkflowReplayWindow(requestID: request.wrappedValue, windows: replayWindows)
                .id(request.wrappedValue)
        }
        .defaultSize(width: 700, height: 540)
        .commandsRemoved()
        Window("Session Log", id: "session-log") {
            EditorSessionDiagnosticsView(diagnostics: sessionDiagnostics)
        }
        .defaultSize(width: 620, height: 400)
        .commandsRemoved()
        Window("Build Diagnostics – \(applicationName)", id: "build-diagnostics") {
            BuildDiagnosticsView(applicationName: applicationName, identity: buildIdentity)
        }
        .defaultSize(width: 660, height: 520)
    }
}

@MainActor
protocol EditorSaveAllDocumentControlling {
    var hasEditedDocuments: Bool { get }
    func saveAllDocuments(_ sender: Any?)
}

extension NSDocumentController: EditorSaveAllDocumentControlling {}

@MainActor
enum EditorSaveAllCommand {
    static func perform(in controller: any EditorSaveAllDocumentControlling) {
        guard controller.hasEditedDocuments else { return }
        controller.saveAllDocuments(nil)
    }
}

@MainActor
struct StartupQtXMLDelivery {
    let document: NSDocument
    let data: Data
}

@MainActor
final class EditorAppDelegate: NSObject, NSApplicationDelegate {
    private let buildIdentity = RuntimeBuildIdentity.current
    private let launchDocument = EditorLaunchDocumentOpener(arguments: CommandLine.arguments)
    private let recoveryRequestGate = EditorRecoveryRequestGate()
    private let compositionRequestGate = EditorRecoveryRequestGate()

    func claimLaunchNeutralPreview(for url: URL) async -> Bool {
        let document = NSDocumentController.shared.document(for: url)
        return await launchDocument.claimNeutralPreview(for: url, document: document)
    }

    func claimStartupPaste(
        for url: URL?, attachedDocument: @MainActor () -> NSDocument?
    ) async -> StartupQtXMLDelivery? {
        // The existing window anchor can attach after SwiftUI starts the file task.
        while launchDocument.hasStartupPaste(for: url), !Task.isCancelled {
            if let document = attachedDocument() {
                guard document.fileURL?.standardizedFileURL == url?.standardizedFileURL,
                    let data = launchDocument.claimStartupPaste(
                        for: url, document: document, isEdited: document.isDocumentEdited)
                else { return nil }
                return StartupQtXMLDelivery(document: document, data: data)
            }
            do { try await Task.sleep(for: .milliseconds(25)) } catch { return nil }
        }
        return nil
    }

    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool {
        !launchDocument.shouldSuppressUntitledDocument
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildIdentity.logStartup(fallbackSubsystem: "com.dalbrecht.mote3d")
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(cancelReferenceComposition(_:)),
            name: EditorCompositionRecoveryChannel.notification, object: Bundle.main.bundleIdentifier)
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(writeRecoveryCopies(_:)),
            name: EditorRecoveryCopyChannel.notification, object: Bundle.main.bundleIdentifier)
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        Task { @MainActor in
            await launchDocument.openRequestedDocument(
                open: { url in
                    let (document, alreadyOpen) = try await NSDocumentController.shared.openDocument(
                        withContentsOf: url, display: !self.launchDocument.hasPasteRequest)
                    if alreadyOpen && self.launchDocument.hasPasteRequest { document.showWindows() }
                    return alreadyOpen ? nil : document
                },
                createUntitled: { try NSDocumentController.shared.openUntitledDocumentAndDisplay(false) },
                displayNew: { object in
                    guard let document = object as? NSDocument else { return }
                    document.makeWindowControllers()
                    document.showWindows()
                },
                reportError: { error in NSApp.presentError(error) })
        }
    }

    @objc nonisolated private func writeRecoveryCopies(_ notification: Notification) {
        guard
            let requestID = EditorRecoveryRequestChannel.requestID(
                notification, bundleIdentifier: Bundle.main.bundleIdentifier,
                processIdentifier: ProcessInfo.processInfo.processIdentifier,
                notificationName: EditorRecoveryCopyChannel.notification)
        else { return }
        let logger = Logger(subsystem: "com.dalbrecht.mote3d", category: "recovery")
        guard recoveryRequestGate.begin() else {
            logger.error(
                "operation=recoveryCopies requestID=\(requestID.uuidString, privacy: .public) cause=alreadyWriting")
            return
        }
        Task { @MainActor in
            defer { recoveryRequestGate.finish() }
            do {
                let report = try await EditorRecoveryCopyRegistry.shared.recover(requestID: requestID)
                logger.info(
                    "operation=recoveryCopies requestID=\(requestID.uuidString, privacy: .public) copied=\(report.copied.count) failed=\(report.failures.count)"
                )
                for failure in report.failures {
                    logger.error(
                        "operation=recoveryCopy requestID=\(requestID.uuidString, privacy: .public) cause=\(String(describing: failure.cause), privacy: .private)"
                    )
                }
                if let cause = report.receiptError {
                    logger.error(
                        "operation=recoveryReceipt requestID=\(requestID.uuidString, privacy: .public) cause=\(String(describing: cause), privacy: .private)"
                    )
                }
            } catch {
                logger.error(
                    "operation=recoveryCopies requestID=\(requestID.uuidString, privacy: .public) cause=\(String(describing: error), privacy: .private)"
                )
            }
        }
    }

    @objc nonisolated private func cancelReferenceComposition(_ notification: Notification) {
        guard
            let requestID = EditorRecoveryRequestChannel.requestID(
                notification, bundleIdentifier: Bundle.main.bundleIdentifier,
                processIdentifier: ProcessInfo.processInfo.processIdentifier,
                notificationName: EditorCompositionRecoveryChannel.notification)
        else { return }
        let logger = Logger(
            subsystem: RuntimeBuildIdentity.current.loggingSubsystem(fallback: "com.dalbrecht.mote3d"),
            category: "recovery")
        guard compositionRequestGate.begin() else {
            logger.error(
                "operation=cancelReferenceComposition requestID=\(requestID.uuidString, privacy: .public) cause=alreadyPending"
            )
            return
        }
        Task { @MainActor in
            defer { compositionRequestGate.finish() }
            let cancelled = EditorCompositionRecovery.shared.cancelLatest()
            Logger(
                subsystem: RuntimeBuildIdentity.current.loggingSubsystem(fallback: "com.dalbrecht.mote3d"),
                category: "recovery"
            )
            .info(
                "operation=cancelReferenceComposition requestID=\(requestID.uuidString, privacy: .public) cancelled=\(cancelled)"
            )
        }
    }
}

private struct EditorAnimationFocusKey: FocusedValueKey { typealias Value = Bool }

private struct EditorTextEditingKey: FocusedValueKey { typealias Value = Bool }

private struct EditorComponentSidebarFocusKey: FocusedValueKey { typealias Value = Bool }

private struct EditorComponentSidebarBrowseSelectionKey: FocusedValueKey {
    typealias Value = @MainActor () -> Void
}

private struct EditorComponentSidebarSelectAllKey: FocusedValueKey {
    typealias Value = ComponentSidebarSelectAllTarget
}

private struct EditorEdgeSidebarSelectAllKey: FocusedValueKey {
    typealias Value = EdgeSidebarSelectAllTarget
}

private struct EditorNodesSidebarSelectAllKey: FocusedValueKey { typealias Value = NodesSidebarSelectAll }

private struct EditorStoreKey: FocusedValueKey { typealias Value = EditorStore }
private struct EditorCanvasFocusKey: FocusedValueKey { typealias Value = @MainActor () -> Bool }

private struct EditorPreviewFocusKey: FocusedValueKey { typealias Value = MeshViewportFocus }
private struct EditorSelectionPropertiesActionKey: FocusedValueKey {
    typealias Value = @MainActor () -> Bool
}

extension FocusedValues {
    var editorSelectionPropertiesAction: (@MainActor () -> Bool)? {
        get { self[EditorSelectionPropertiesActionKey.self] }
        set { self[EditorSelectionPropertiesActionKey.self] = newValue }
    }

    var editorAnimationFocus: Bool? {
        get { self[EditorAnimationFocusKey.self] }
        set { self[EditorAnimationFocusKey.self] = newValue }
    }

    var editorTextEditing: Bool? {
        get { self[EditorTextEditingKey.self] }
        set { self[EditorTextEditingKey.self] = newValue }
    }

    var editorComponentSidebarFocus: Bool? {
        get { self[EditorComponentSidebarFocusKey.self] }
        set { self[EditorComponentSidebarFocusKey.self] = newValue }
    }

    var editorComponentSidebarBrowseSelection: (@MainActor () -> Void)? {
        get { self[EditorComponentSidebarBrowseSelectionKey.self] }
        set { self[EditorComponentSidebarBrowseSelectionKey.self] = newValue }
    }

    var editorComponentSidebarSelectAll: ComponentSidebarSelectAllTarget? {
        get { self[EditorComponentSidebarSelectAllKey.self] }
        set { self[EditorComponentSidebarSelectAllKey.self] = newValue }
    }

    var editorEdgeSidebarSelectAll: EdgeSidebarSelectAllTarget? {
        get { self[EditorEdgeSidebarSelectAllKey.self] }
        set { self[EditorEdgeSidebarSelectAllKey.self] = newValue }
    }

    var editorNodesSidebarSelectAll: NodesSidebarSelectAll? {
        get { self[EditorNodesSidebarSelectAllKey.self] }
        set { self[EditorNodesSidebarSelectAllKey.self] = newValue }
    }

    var editorPreviewFocus: MeshViewportFocus? {
        get { self[EditorPreviewFocusKey.self] }
        set { self[EditorPreviewFocusKey.self] = newValue }
    }

    var editorCanvasFocus: (@MainActor () -> Bool)? {
        get { self[EditorCanvasFocusKey.self] }
        set { self[EditorCanvasFocusKey.self] = newValue }
    }

    var editorStore: EditorStore? {
        get { self[EditorStoreKey.self] }
        set { self[EditorStoreKey.self] = newValue }
    }
}
