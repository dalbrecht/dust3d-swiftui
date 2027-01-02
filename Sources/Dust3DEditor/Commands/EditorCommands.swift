import AppKit
import Dust3DEditorModel
import Dust3DRendering
import SwiftUI

/// The editor's menus. They read the focused window's values here rather than in `Dust3DEditorApp`, because a window
/// publishes new actions each time it updates. If the app read them, each update would rebuild the window, which would
/// publish again without end (#717).
struct EditorCommands: Commands {
    let applicationName: String
    let pasteboard: EditorPasteboard
    let replayWindows: WorkflowReplayWindows
    let nativeUndoCommands: NativeUndoCommandState
    @Environment(\.openWindow) private var openWindow
    #if MOTE3D_EXPERIMENTAL_GENERATED_RIG
        @FocusedValue(\.editorRestPreviewActions) private var restPreviewActions
    #endif
    @FocusedValue(\.editorStore) private var store
    @FocusedValue(\.editorSelectionPropertiesAction) private var selectionPropertiesAction
    @FocusedValue(\.editorInspectorNavigation) private var navigateInspector
    @FocusedValue(\.editorSidebarVisibility) private var isSidebarPresented
    @FocusedValue(\.editorCanvasFocus) private var focusCanvas
    @FocusedValue(\.editorGeometryExportAction) private var geometryExportAction
    @FocusedValue(\.rigAssignmentCommand) private var rigAssignmentCommand
    @FocusedValue(\.editorPreviewCameraActions) private var previewCameraActions
    @FocusedValue(\.editorPreviewFocus) private var previewFocus
    @FocusedValue(\.editorPreviewDisplayActions) private var previewDisplayActions
    @FocusedValue(\.editorAnimationFocus) private var isAnimationFocused
    @FocusedValue(\.editorTextEditing) private var isEditingText
    @FocusedValue(\.editorComponentSidebarBrowseSelection) private var browseSidebarSelection
    @FocusedValue(\.editorComponentSidebarFocus) private var isComponentSidebarFocused

    private var focusCanvasMenuButton: some View {
        let window = NSApp.keyWindow
        let command = EditorCanvasFocusCommand(window: window, focus: focusCanvas)
        return Button("Focus Canvas") {
            let currentWindow = NSApp.keyWindow
            let hasSheet = currentWindow?.attachedSheet != nil || currentWindow?.sheetParent != nil
            _ = command.perform(in: currentWindow, hasSheet: hasSheet || NSApp.modalWindow != nil)
        }
        .disabled(!command.isAvailable(in: window, hasSheet: rigAssignmentFocus.hasSheet))
    }

    private var nativeTextEditor: NSTextView? {
        _ = nativeUndoCommands.revision
        _ = isEditingText
        guard let view = NSApp.keyWindow?.firstResponder as? NSTextView, view.isEditable else { return nil }
        return view
    }

    private var hasTextEditingFocus: Bool {
        EditorCommandScope.hasTextEditingFocus(
            swiftUIFocus: isEditingText == true, hasNativeEditor: nativeTextEditor != nil)
    }

    private var canDeleteGraphSelection: Bool {
        EditorCommandScope.allowsGraphDelete(
            animationFocus: isAnimationFocused == true, nativeTextFocus: hasTextEditingFocus,
            componentSidebarFocus: isComponentSidebarFocused == true)
            && store?.canDeleteGraphSelection == true
    }

    private var rigAssignmentFocus: RigAssignmentCommandFocus {
        let window = NSApp.keyWindow
        return RigAssignmentCommandFocus(
            hasKeyWindow: window != nil,
            hasSheet: window?.attachedSheet != nil || window?.sheetParent != nil || NSApp.modalWindow != nil,
            textEditing: hasTextEditingFocus,
            animationFocused: isAnimationFocused == true)
    }

    private var canOfferExportCancellation: Bool {
        let focus = rigAssignmentFocus
        return EditorCommandScope.canOfferExportCancellation(
            hasKeyWindow: focus.hasKeyWindow, hasSheet: focus.hasSheet,
            canCancelExport: geometryExportAction?.owner === store && geometryExportAction?.cancel != nil)
    }

    private var escapeDestination: EditorCommandScope.EscapeDestination {
        let focus = rigAssignmentFocus
        return EditorCommandScope.escapeDestination(
            hasKeyWindow: focus.hasKeyWindow, hasSheet: focus.hasSheet,
            nativeTextFocus: focus.textEditing, animationFocus: focus.animationFocused,
            hasCanvasInput: store?.canvasInputCancellationAction() != nil,
            canCancelExport: geometryExportAction?.owner === store && geometryExportAction?.cancel != nil)
    }

    var body: some Commands {
        Group {
            CommandGroup(replacing: .appInfo) {
                Button("About \(applicationName)") {
                    ApplicationAboutPanel.show(applicationName: applicationName)
                }
            }
            CommandGroup(after: .help) {
                Button("Build Diagnostics") { openWindow(id: "build-diagnostics") }
                Button("Keyboard Shortcuts") { openWindow(id: "keyboard-shortcuts") }
                Divider()
                ForEach(ApplicationHelpLink.allCases, id: \.self) { link in
                    Button(link.title) { link.open() }
                }
            }
            CommandGroup(replacing: .undoRedo) {
                Button("Undo") {
                    EditorCommandScope.routeUndo(
                        hasNativeEditor: nativeTextEditor != nil,
                        nativeAction: { nativeTextEditor?.undoManager?.undo() }, documentAction: { store?.undo() })
                }
                .keyboardShortcut("z")
                .disabled(nativeTextEditor.map { $0.undoManager?.canUndo != true } ?? (store?.canUndo != true))
                Button("Redo") {
                    EditorCommandScope.routeUndo(
                        hasNativeEditor: nativeTextEditor != nil,
                        nativeAction: { nativeTextEditor?.undoManager?.redo() }, documentAction: { store?.redo() })
                }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(nativeTextEditor.map { $0.undoManager?.canRedo != true } ?? (store?.canRedo != true))
            }
            EditorClipboardCommands(pasteboard: pasteboard)
            CommandGroup(after: .saveItem) {
                Button("Save All") { EditorSaveAllCommand.perform(in: NSDocumentController.shared) }
                if canOfferExportCancellation, let window = NSApp.keyWindow,
                    let action = geometryExportAction, let cancel = action.cancel
                {
                    let offersEscape = escapeDestination == .export
                    Button("Cancel Geometry Export") {
                        guard NSApp.keyWindow === window, store === action.owner, canOfferExportCancellation,
                            !offersEscape || escapeDestination == .export
                        else { return }
                        cancel()
                    }
                    .keyboardShortcut(offersEscape ? .cancelAction : nil)
                }
            }
            EditorGeometryExportCommands()
            InspectorCommands()
            CommandGroup(after: .windowArrangement) {
                let window = NSApp.keyWindow
                let navigate = navigateInspector
                Button("Show Rig Settings") {
                    guard let window, NSApp.keyWindow === window, !rigAssignmentFocus.hasSheet else { return }
                    navigate?(.rig)
                }
                .disabled(window == nil || navigate == nil || rigAssignmentFocus.hasSheet)
                Button("Show Animations Inspector") {
                    guard let window, NSApp.keyWindow === window, !rigAssignmentFocus.hasSheet else { return }
                    navigate?(.animations)
                }
                .keyboardShortcut("a", modifiers: [.command, .option])
                .disabled(window == nil || navigate == nil || rigAssignmentFocus.hasSheet)
                Divider()
                Button("Session Log") { openWindow(id: "session-log") }
                let command = store?.workflowReplayCommand
                Button("Replay Steps…") {
                    command?.invoke(in: store, windows: replayWindows) { id in
                        openWindow(id: "workflow-replay", value: id)
                    }
                }
                .disabled(command == nil || !replayWindows.hasCapacity)
            }
            CommandGroup(after: .toolbar) {
                let browseWindow = NSApp.keyWindow
                let browseOwner = store
                let browseSelected = browseSidebarSelection
                Button("Browse Selected Component Group") {
                    guard let browseWindow, NSApp.keyWindow === browseWindow,
                        store === browseOwner, !rigAssignmentFocus.hasSheet,
                        isComponentSidebarFocused == true, !hasTextEditingFocus
                    else { return }
                    browseSelected?()
                }
                .disabled(
                    browseWindow == nil || browseSelected == nil || rigAssignmentFocus.hasSheet || hasTextEditingFocus
                )
                .keyboardShortcut(
                    isComponentSidebarFocused == true && !hasTextEditingFocus
                        ? KeyboardShortcut(.downArrow, modifiers: [.command]) : nil)
                let browseParent = browseOwner?.componentBrowseParentAction()
                Button("Go to Enclosing Component Group") {
                    guard let browseWindow, NSApp.keyWindow === browseWindow,
                        store === browseOwner, !rigAssignmentFocus.hasSheet
                    else { return }
                    browseParent?()
                }
                .disabled(browseWindow == nil || browseParent == nil || rigAssignmentFocus.hasSheet)
                .keyboardShortcut(
                    isComponentSidebarFocused == true && !hasTextEditingFocus
                        ? KeyboardShortcut(.upArrow, modifiers: [.command]) : nil)
                let window = NSApp.keyWindow
                let navigate = navigateInspector
                let isVisible = isSidebarPresented == true
                Button(isVisible ? "Hide Sidebar" : "Show Sidebar") {
                    guard let window, NSApp.keyWindow === window, !rigAssignmentFocus.hasSheet else { return }
                    navigate?(.sidebar(!isVisible))
                }
                .keyboardShortcut("s", modifiers: [.control, .command])
                .disabled(window == nil || navigate == nil || isSidebarPresented == nil || rigAssignmentFocus.hasSheet)
                let ownsPreviewWindow: @MainActor () -> Bool = { [weak window] in
                    guard let window, NSApp.keyWindow === window else { return false }
                    return window.attachedSheet == nil && window.sheetParent == nil && NSApp.modalWindow == nil
                }
                let retryPreview = store?.previewRetryAction(ownsWindow: ownsPreviewWindow)
                Button("Retry Preview") { retryPreview?() }
                    .disabled(retryPreview == nil)
                let retryMaterials = store?.materialRetryAction(ownsWindow: ownsPreviewWindow)
                Button("Retry Materials") { retryMaterials?() }
                    .disabled(retryMaterials == nil)
                let allowsPreviewShortcuts = rigAssignmentFocus.allowsAssignment
                #if MOTE3D_EXPERIMENTAL_GENERATED_RIG
                    Picker(
                        "Preview Mode",
                        selection: Binding(
                            get: { restPreviewActions?.mode ?? .model },
                            set: { restPreviewActions?.setMode($0) })
                    ) {
                        Text("Model").tag(GeneratedRigPreviewSession.Presentation.model)
                        Text("Generated Rest").tag(GeneratedRigPreviewSession.Presentation.generatedRest)
                    }
                    .disabled(restPreviewActions?.canChangeMode != true)
                    Menu("Generated Rest") {
                        Toggle(
                            "Show Model",
                            isOn: Binding(
                                get: { restPreviewActions?.showsModel == true },
                                set: { restPreviewActions?.setShowsModel($0) }))
                        Toggle(
                            "Show Bones",
                            isOn: Binding(
                                get: { restPreviewActions?.showsBones == true },
                                set: { restPreviewActions?.setShowsBones($0) }))
                        Toggle(
                            "Show Weights",
                            isOn: Binding(
                                get: { restPreviewActions?.showsWeights == true },
                                set: { restPreviewActions?.setShowsWeights($0) }))
                        Divider()
                        Button("Reveal Selected Joint") { restPreviewActions?.revealSelectedJoint() }
                            .disabled(restPreviewActions?.canRevealSelectedJoint != true)
                    }
                    .disabled(restPreviewActions?.canChangeVisibility != true)
                    Divider()
                #endif
                let previewOwner = store
                let previewWindow = NSApp.keyWindow
                let ownsPreviewMenu: @MainActor () -> Bool = { [weak previewOwner, weak previewWindow] in
                    guard let previewOwner, let previewWindow else { return false }
                    return NSApp.keyWindow === previewWindow && store === previewOwner && !rigAssignmentFocus.hasSheet
                }
                let display = previewDisplayActions?.scoped(to: ownsPreviewMenu)
                let camera = previewCameraActions?.scoped(to: ownsPreviewMenu)
                Toggle(
                    "Wireframe",
                    isOn: Binding(
                        get: { display?.isWireframe == true },
                        set: { display?.setWireframe($0) })
                )
                .disabled(display?.canChangeWireframe != true)
                .keyboardShortcut(allowsPreviewShortcuts ? KeyboardShortcut("w", modifiers: []) : nil)
                Toggle(
                    "Model Colors",
                    isOn: Binding(
                        get: { display?.showsModelColors == true },
                        set: { display?.setModelColors($0) })
                )
                .disabled(display?.canChangeModelColors != true)
                Divider()
                Toggle(
                    "Rotate Preview Automatically",
                    isOn: Binding(
                        get: { [weak previewOwner] in
                            ownsPreviewMenu() && camera?.supportsAutomaticOrbit == true
                                && previewOwner?.automaticallyOrbitsPreview == true
                        },
                        set: { [weak previewOwner] enabled in
                            guard camera?.canAutomaticallyOrbit == true else { return }
                            previewOwner?.automaticallyOrbitsPreview = enabled
                        })
                )
                .disabled(camera?.canAutomaticallyOrbit != true)
                .keyboardShortcut(allowsPreviewShortcuts ? KeyboardShortcut("r", modifiers: []) : nil)
                .help("Pauses during dragging, while inactive, and when Reduce Motion is enabled.")
                Button("Focus 3D Preview") {
                    guard !rigAssignmentFocus.hasSheet else { return }
                    previewFocus?.moveFocus(in: NSApp.keyWindow)
                }
                .disabled(previewFocus == nil || rigAssignmentFocus.hasSheet)
                PreviewCameraMenu(
                    title: "Preview Camera", isEnabled: camera?.canMove == true,
                    allowsZoomShortcuts: allowsPreviewShortcuts,
                    move: { camera?.move($0) }, fit: { camera?.fit() },
                    canvasWheelZoom: Binding(
                        get: { [weak previewOwner] in
                            ownsPreviewMenu() && previewOwner?.canvasWheelZoomEnabled == true
                        },
                        set: { [weak previewOwner] enabled in
                            guard camera?.canZoomFromCanvas == true else { return }
                            previewOwner?.setCanvasWheelZoomEnabled(enabled)
                        }),
                    canZoomFromCanvas: camera?.canZoomFromCanvas == true)
            }
            CommandMenu("Canvas") {
                focusCanvasMenuButton
                let openProperties = store.flatMap {
                    $0.canvasComponentPropertiesAction(
                        profileLease: $0.canvasProfiles.isDualProfile ? $0.canvasProfiles.lease : nil)
                }
                Button("Edit Owning Component Properties…") { _ = openProperties?(false) }
                    .disabled(openProperties == nil)
                Button("Switch Editing Profile") { _ = store?.switchSelectedCanvasProfile() }
                    .disabled(store?.canSwitchSelectedCanvasProfile != true)
                Divider()
                let setAddMode = store?.addPlacementToggleAction()
                Toggle(
                    "Add Nodes with Pointer",
                    isOn: Binding(
                        get: { store?.isAddingNodes == true },
                        set: { setAddMode?($0) })
                ).disabled(store?.isAddingNodes != true && store?.canBeginAddMode != true)
                Toggle(
                    "Move Origin",
                    isOn: Binding(get: { store?.isMovingOrigin == true }, set: { store?.setMovingOrigin($0) })
                )
                .disabled(
                    store?.canSave != true || store?.snapshot?.origin == nil || store?.isSelectingRigEdges == true)
                Button("Center Origin on Model") { store?.centerOriginOnModel() }
                    .disabled(store?.canSave != true)
                let canvasOwner = store
                let canvasWindow = NSApp.keyWindow
                let selectGraphOwner = canvasOwner?.selectedGraphOwningComponentAction()
                let cancelCanvasInput = canvasOwner?.canvasInputCancellationAction()
                if escapeDestination == .canvas {
                    Button("Cancel Canvas Input") {
                        guard NSApp.keyWindow === canvasWindow, store === canvasOwner, escapeDestination == .canvas
                        else { return }
                        cancelCanvasInput?()
                    }
                    .keyboardShortcut(.escape, modifiers: [])
                } else {
                    Button("Cancel Canvas Input") {
                        guard NSApp.keyWindow === canvasWindow, store === canvasOwner else { return }
                        cancelCanvasInput?()
                    }
                    .disabled(canvasWindow == nil || cancelCanvasInput == nil)
                }
                Divider()
                Button("Select All Nodes") { store?.selectAllNodes() }
                    .keyboardShortcut("a", modifiers: [.command, .shift])
                    .disabled(store?.canSave != true || store?.isSelectingRigEdges == true)
                let selectEditableGeometry = canvasOwner?.selectEditableGeometryAction()
                Button("Select Editable Geometry") {
                    guard let canvasWindow, NSApp.keyWindow === canvasWindow, store === canvasOwner,
                        rigAssignmentFocus.allowsAssignment, isComponentSidebarFocused != true
                    else { return }
                    selectEditableGeometry?()
                }
                .disabled(
                    canvasWindow == nil || selectEditableGeometry == nil || !rigAssignmentFocus.allowsAssignment
                        || isComponentSidebarFocused == true
                )
                .help("Select visible editable nodes and edges while keeping locked geometry out of the selection.")
                Button("Select Owning Component") {
                    guard let canvasWindow, NSApp.keyWindow === canvasWindow, store === canvasOwner,
                        rigAssignmentFocus.allowsAssignment
                    else { return }
                    selectGraphOwner?()
                }
                .disabled(canvasWindow == nil || selectGraphOwner == nil || !rigAssignmentFocus.allowsAssignment)
                Button("Select Whole Part") {
                    if let target = store?.wholePartActionTarget { store?.selectWholePart(target) }
                }
                .disabled(store?.wholePartActionTarget.map { store?.canSelectWholePart($0) == true } != true)
                let showSelectionProperties = selectionPropertiesAction
                Button("Show Selection Properties") {
                    guard let canvasWindow, NSApp.keyWindow === canvasWindow, store === canvasOwner,
                        !rigAssignmentFocus.hasSheet
                    else { return }
                    _ = showSelectionProperties?()
                }
                .disabled(showSelectionProperties == nil || canvasWindow == nil || rigAssignmentFocus.hasSheet)
                Button("Clear Selection") { store?.select(nil) }
                    .disabled(store?.canSave != true)
                CanvasPartStateMenu(store: store) { [capturedStore = store, capturedWindow = NSApp.keyWindow] in
                    store === capturedStore && NSApp.keyWindow === capturedWindow && rigAssignmentFocus.allowsAssignment
                }
                Menu("Part Visibility") {
                    CanvasHideAllPartsButton(store: store)
                    CanvasPartIsolationButtons(store: store)
                }
                Menu("Transform Selection") {
                    ForEach(SelectionTransform.allCases, id: \.self) { transform in
                        Button(transform.rawValue) { store?.transformSelection(transform) }
                            .disabled(store?.canTransformSelection(transform) != true)
                    }
                }
                .disabled(store?.canTransform != true)
                let canvasCommandIsInScope: @MainActor () -> Bool = {
                    NSApp.keyWindow === canvasWindow && store === canvasOwner && rigAssignmentFocus.allowsAssignment
                }
                let decreaseRadius = canvasOwner?.canvasRadiusAction(direction: -1, isInScope: canvasCommandIsInScope)
                let increaseRadius = canvasOwner?.canvasRadiusAction(direction: 1, isInScope: canvasCommandIsInScope)
                Button("Decrease Radius") { decreaseRadius?() }.disabled(decreaseRadius == nil)
                Button("Increase Radius") { increaseRadius?() }.disabled(increaseRadius == nil)
                CanvasRotationMenuButtons(store: canvasOwner, isInScope: canvasCommandIsInScope)
                OrthogonalQuarterTurnMenu(
                    actions: OrthogonalQuarterTurnActions(store: canvasOwner, isInScope: canvasCommandIsInScope))
                CanvasPrecisionMenu(
                    actions: CanvasPrecisionActions(store: canvasOwner, isInScope: canvasCommandIsInScope))
                GraphColorizeMenu(store: store)
                DescendantRotationMenu(store: store)
                NodeConnectionControls(store: store)
                let graphOwner = store
                let graphWindow = NSApp.keyWindow
                let admitsGraphCommand: @MainActor () -> Bool = {
                    guard let graphWindow, NSApp.keyWindow === graphWindow else { return false }
                    return store === graphOwner && !rigAssignmentFocus.hasSheet
                }
                ForEach([GraphSelectionAction.reduceNodes, .insertMidpoints, .reverseEdges], id: \.self) { action in
                    let invoke = graphOwner?.canvasGraphEditAction(action)
                    Button(action.title) {
                        guard admitsGraphCommand() else { return }
                        invoke?()
                    }
                    .disabled(invoke == nil || !admitsGraphCommand())
                }
                Button("Reverse Edges Between Selected Nodes") {
                    guard admitsGraphCommand(), graphOwner?.canReverseEdgesBetweenSelectedNodes == true else { return }
                    graphOwner?.reverseSelectedEdges()
                }
                .disabled(!admitsGraphCommand() || graphOwner?.canReverseEdgesBetweenSelectedNodes != true)
                let deleteGraph = graphOwner?.canvasGraphEditAction(.deleteSelection)
                Button("Delete Graph Selection") {
                    guard admitsGraphCommand(), canDeleteGraphSelection else { return }
                    deleteGraph?()
                }
                .keyboardShortcut(.delete, modifiers: [])
                .disabled(deleteGraph == nil || !admitsGraphCommand() || !canDeleteGraphSelection)
                Divider()
                ForEach(EditingConstraint.allCases, id: \.self) { constraint in
                    Toggle(
                        "Lock \(constraint.rawValue)",
                        isOn: Binding(
                            get: { store?.locks.contains(constraint) == true },
                            set: { store?.setLock(constraint, isLocked: $0) })
                    )
                    .keyboardShortcut(shortcut(for: constraint), modifiers: [.command, .option])
                    .disabled(store?.canSave != true)
                }
            }
        }
        EditorReferenceImageCommands()
        CommandMenu("Rig") {
            if let rigAssignmentCommand, rigAssignmentCommand.canInvoke(in: store, focus: rigAssignmentFocus) {
                Button("Assign Selected Edges to Bone") {
                    rigAssignmentCommand.invoke(in: store, focus: rigAssignmentFocus)
                }
                .keyboardShortcut(.return, modifiers: [.command])
            } else {
                Button("Assign Selected Edges to Bone") {}
                    .disabled(true)
            }
        }
    }

    private func shortcut(for constraint: EditingConstraint) -> KeyEquivalent {
        switch constraint {
        case .x: "x"
        case .y: "y"
        case .z: "z"
        case .radius: "r"
        }
    }
}
