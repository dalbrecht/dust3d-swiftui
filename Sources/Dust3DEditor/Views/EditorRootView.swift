import Accessibility
import AppKit
import Dust3DDocument
import Dust3DEditorModel
import Dust3DKit
import Dust3DRendering
import SwiftUI

enum EditorInspectorSection: String, CaseIterable, Hashable {
    case selection = "Selection"
    case animations = "Animations"
}

struct EditorPreviewFailureNotice: Equatable {
    static let unavailableTitle = String(localized: "Preview unavailable")
    let issue: String
    let isUnavailable: Bool

    init?(rendererError: String?, generationError: String?, hasMesh: Bool) {
        guard let issue = rendererError ?? generationError else { return nil }
        self.issue = issue
        isUnavailable = rendererError != nil || !hasMesh
    }

    var staleMessage: String {
        String(localized: "Preview out of date: \(issue)")
    }

    func announcement(isKeyWindow: Bool) -> String? {
        guard isKeyWindow else { return nil }
        return isUnavailable ? String(localized: "\(Self.unavailableTitle). \(issue)") : staleMessage
    }
}

struct EditorInspectorPresentation {
    var isPresented = true
    var section = EditorInspectorSection.selection

    mutating func showSelectionProperties() {
        section = .selection
        isPresented = true
    }
}

struct EditorRootView: View {
    @Binding var file: EditorFileDocument
    let sourceURL: URL?
    private let claimStartupPaste: @MainActor (URL?, @MainActor () -> NSDocument?) async -> StartupQtXMLDelivery?
    private let claimLaunchNeutralPreview: @MainActor (URL) async -> Bool
    @State private var store: EditorStore
    @State private var canvasFocus = CanvasProfileFocusControl()
    @State private var previewFocus = MeshViewportFocus()
    @State private var exportDestinations: EditorGeometryExportDestinationService
    @State private var exportWorkflow: EditorGeometryExportWorkflow
    @State private var isSidebarPresented = true
    @State private var sidebarNodeQuery = ""
    @State private var sidebarDisclosure = ComponentSidebarDisclosure()
    @State private var rigInspectorDocumentID: UUID?
    @State private var inspectorPresentation = EditorInspectorPresentation()
    @State private var recoveryRegistrationID: UUID?
    @State private var isImportingReferenceImage = false
    @State private var referenceImageImportRequest: UUID?
    @State private var admitReferenceImageImport: (@MainActor () -> Bool)?
    @State private var referenceComposition: ReferenceCompositionPresentation?
    @State private var isOpeningDroppedDocument = false
    #if MOTE3D_EXPERIMENTAL_GENERATED_RIG
        @State private var restPreview: GeneratedRigPreviewSession
    #endif

    init(
        file: Binding<EditorFileDocument>, sourceURL: URL? = nil,
        diagnostics: EditorSessionDiagnostics? = nil,
        claimLaunchNeutralPreview: @escaping @MainActor (URL) async -> Bool = { _ in false },
        claimStartupPaste: @escaping @MainActor (URL?, @MainActor () -> NSDocument?) async -> StartupQtXMLDelivery? = {
            _, _ in nil
        }
    ) {
        let store = EditorStore(
            exportService: DocumentExportFileService(encoder: EditorModelExportEncoder()),
            animationCatalog: NativeAnimationCatalogLoader(), diagnostics: diagnostics)
        let destinations = EditorGeometryExportDestinationService()
        _file = file
        self.sourceURL = sourceURL
        self.claimLaunchNeutralPreview = claimLaunchNeutralPreview
        self.claimStartupPaste = claimStartupPaste
        _store = State(initialValue: store)
        _exportDestinations = State(initialValue: destinations)
        _exportWorkflow = State(
            initialValue: EditorGeometryExportWorkflow(
                store: store, destinations: destinations, diagnostics: diagnostics))
        #if MOTE3D_EXPERIMENTAL_GENERATED_RIG
            _restPreview = State(
                initialValue: GeneratedRigPreviewSession(readSnapshot: { [weak store] in store?.snapshot }))
        #endif
    }

    private var selectionPropertiesAction: (@MainActor () -> Bool)? {
        store.selectionPropertiesAction { inspectorPresentation.showSelectionProperties() }
    }

    var body: some View {
        let fitAction = toolbarFitAction
        editorLayout
            .frame(minWidth: 800, minHeight: 600)
            .inspector(isPresented: $inspectorPresentation.isPresented) {
                inspectorContent.inspectorColumnWidth(min: 250, ideal: 250, max: 400)
            }
            #if MOTE3D_EXPERIMENTAL_GENERATED_RIG
                .environment(restPreview)
            #endif
            .sheet(item: $referenceComposition) { presentation in
                ReferenceCompositionSheet(
                    store: store, target: presentation.target, droppedSources: presentation.droppedSources)
            }
            .sheet(item: canvasComponentPropertiesBinding) { properties in
                CanvasComponentPropertiesSheet(store: store, properties: properties)
            }
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    Toggle(isOn: $isSidebarPresented) {
                        Label("Sidebar", systemImage: "sidebar.left")
                    }
                    .toggleStyle(.button)
                    .accessibilityIdentifier("editor.sidebar.visibility")
                    .help("Show or hide the sidebar")
                }
                ToolbarItemGroup {
                    Button(action: openDocument) {
                        Label("Open", systemImage: "folder")
                    }
                    Button {
                        NSApp.sendAction(#selector(NSDocument.save(_:)), to: nil, from: nil)
                    } label: {
                        Label("Save", systemImage: "square.and.arrow.down")
                    }.disabled(!store.canSave)
                    EditorGeometryExportMenu(canExport: exportWorkflow.canBegin) { format in
                        exportWorkflow.begin(format: format, sourceURL: sourceURL)
                    }
                    Divider()
                    Button {
                        store.undo()
                    } label: {
                        Label("Undo", systemImage: "arrow.uturn.backward")
                    }.disabled(!store.canUndo)
                    Button {
                        store.redo()
                    } label: {
                        Label("Redo", systemImage: "arrow.uturn.forward")
                    }.disabled(!store.canRedo)
                    Button {
                        fitAction()
                    } label: {
                        Label("Fit", systemImage: "arrow.up.left.and.arrow.down.right")
                    }
                    EditorInspectorVisibilityControl(isPresented: $inspectorPresentation.isPresented)
                    let navigateInspector = inspectorNavigation
                    Button {
                        navigateInspector?(.animations)
                    } label: {
                        Label("Animations", systemImage: "film")
                    }
                    .disabled(navigateInspector == nil)
                    .accessibilityLabel("Show animations inspector")
                    Toggle(isOn: previewWireframe) { Label("Wireframe", systemImage: "square.3.layers.3d") }
                }
            }
            .background(EditorExportWindowAnchor(service: exportDestinations).frame(width: 0, height: 0))
            .background {
                if let requestID = store.componentColorImageChoiceRequestID {
                    ComponentColorImagePicker(store: store, requestID: requestID)
                        .id(requestID)
                }
                if let requestID = store.partModelChoiceRequestID {
                    PartModelPicker(store: store, requestID: requestID)
                        .id(requestID)
                }
                if let requestID = store.qtXMLFilePasteRequestID {
                    QtXMLFilePicker(store: store, requestID: requestID)
                        .id(requestID)
                }
            }
            .focusedSceneValue(\.editorStore, store)
            .focusedSceneValue(\.editorSelectionPropertiesAction, selectionPropertiesAction)
            .focusedSceneValue(\.editorReferenceImageActions, referenceImageActions)
            .focusedSceneValue(\.editorInspectorNavigation, inspectorNavigation)
            .focusedSceneValue(\.editorSidebarVisibility, isSidebarPresented)
            .focusedSceneValue(\.editorPreviewCameraActions, previewCameraActions)
            .focusedSceneValue(\.editorPreviewDisplayActions, previewDisplayActions)
            .focusedSceneValue(\.editorRestPreviewActions, restPreviewActions)
            .focusedSceneValue(
                \.editorGeometryExportAction,
                EditorGeometryExportAction(
                    owner: store,
                    canPerform: exportWorkflow.canBegin,
                    perform: { format in exportWorkflow.begin(format: format, sourceURL: sourceURL) },
                    cancel: exportWorkflow.cancellationAction())
            )
            .onChange(of: sourceURL) { exportWorkflow.sourceDidChange() }
            .onChange(of: store.snapshot?.documentIdentity) {
                exportWorkflow.sourceDidChange()
                sidebarDisclosure.restore(from: store.snapshot)
            }
            .onChange(of: store.snapshot?.documentRevision) { exportWorkflow.sourceDidChange() }
            .task(id: file.identity) { await loadCurrentDocument() }
            .onDisappear(perform: stopDocument)
    }

    private var canvasComponentPropertiesBinding: Binding<CanvasComponentProperties?> {
        Binding(
            get: { store.canvasComponentProperties },
            set: { store.canvasComponentProperties = $0 })
    }

    private func loadCurrentDocument() async {
        let identifier = file.identity
        let version = file.saveVersion
        let launchPaste = await claimStartupPaste(sourceURL) { exportDestinations.attachedDocument }
        let shouldHidePreviewColors =
            if let sourceURL {
                await claimLaunchNeutralPreview(sourceURL)
            } else {
                false
            }
        guard !Task.isCancelled, file.identity == identifier else { return }
        if shouldHidePreviewColors { store.showsPreviewColor = false }
        if let recoveryRegistrationID { EditorRecoveryCopyRegistry.shared.unregister(recoveryRegistrationID) }
        let recoveryStore = store
        recoveryRegistrationID = identifier
        EditorRecoveryCopyRegistry.shared.register(identifier) { [weak recoveryStore] in
            guard let recoveryStore else { throw EditorRecoveryCopyError.stopped }
            return try recoveryStore.recoverySnapshot(documentID: identifier)
        }
        store.onDocumentChanged = { file.data = $0 }
        store.onEditingChanged = { file.setEditing($0) }
        await store.load(data: file.data, fileIdentity: identifier)
        guard let launchPaste, !Task.isCancelled, file.identity == identifier, file.saveVersion == version else {
            return
        }
        let document = launchPaste.document
        let attachedDocument = exportDestinations.attachedDocument
        guard document === attachedDocument else { return }
        let documentURL = document.fileURL?.standardizedFileURL
        let expectedURL = sourceURL?.standardizedFileURL
        guard documentURL == expectedURL, !document.isDocumentEdited else { return }
        store.applyStartupQtXML(
            launchPaste.data, fileIdentity: identifier, settlesNewDocumentOrigin: sourceURL == nil)
    }

    private func stopDocument() {
        if let recoveryRegistrationID { EditorRecoveryCopyRegistry.shared.unregister(recoveryRegistrationID) }
        recoveryRegistrationID = nil
        exportWorkflow.stop()
        #if MOTE3D_EXPERIMENTAL_GENERATED_RIG
            restPreview.stop()
        #endif
        store.stop()
    }

    private var inspectorNavigation: (@MainActor (EditorInspectorDestination) -> Void)? {
        let fileIdentity = file.identity
        let source = $file
        let ownsWindow: @MainActor () -> Bool = { source.wrappedValue.identity == fileIdentity }
        return store.inspectorNavigationAction(fileIdentity: fileIdentity, ownsWindow: ownsWindow) { destination in
            switch destination {
            case .sidebar(let visible):
                isSidebarPresented = visible
            case .rig:
                inspectorPresentation.isPresented = true
                inspectorPresentation.section = .selection
                rigInspectorDocumentID = store.snapshot?.documentIdentity
            case .animations:
                inspectorPresentation.isPresented = true
                inspectorPresentation.section = .animations
            }
        }
    }

    private var editorSidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Nodes").font(.headline)
                Spacer()
                Menu {
                    Button("Add Node", action: store.addNodeAction()).disabled(!store.canAddNode)
                    Button("New Part", action: store.addNodeAction(newPart: true))
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Create node or part")
                .disabled(!store.canAddNewPart)
            }.padding(12)
            Divider()
            CanvasNodeSidebar(store: store, query: $sidebarNodeQuery)
            ComponentSidebar(store: store, disclosure: sidebarDisclosure)
            ComponentGroupDropConfirmation(store: store)
            PartSidebar(store: store)
            EdgeSidebar(store: store)
        }
        .frame(width: 180)
        .task(id: ComponentPictures.Request(store: store)) {
            await store.componentPictures.refresh(
                store.snapshot, isPreviewBusy: store.isGenerating || store.isUpdatingMaterials)
        }
    }

    private var editorLayout: some View {
        let fileIdentity = file.identity
        let source = $file
        return HStack(spacing: 0) {
            if isSidebarPresented {
                editorSidebar
                Divider()
            }
            VStack(spacing: 0) {
                if let error = store.errorMessage {
                    HStack {
                        Label(error, systemImage: "exclamationmark.triangle")
                        Spacer()
                        Button("Dismiss") { store.errorMessage = nil }
                    }
                    .padding(10)
                    Divider()
                }
                EditorGeometryExportStatusView(
                    phase: exportWorkflow.phase, format: exportWorkflow.format,
                    onCancel: exportWorkflow.cancel, onDismiss: exportWorkflow.dismissResult,
                    onReveal: { NSWorkspace.shared.activateFileViewerSelecting([$0]) }
                )
                .onChange(of: store.errorMessage) { _, message in
                    if let announcement = exportWorkflow.phase.editorErrorAnnouncement(
                        message, isKeyWindow: exportDestinations.hasActiveDocumentWindow)
                    {
                        AccessibilityNotification.Announcement(announcement).post()
                    }
                }
                HSplitView {
                    VStack(spacing: 0) {
                        CanvasProfileHeader(
                            store: store, focusControl: canvasFocus, fileIdentity: fileIdentity,
                            ownsWindow: { source.wrappedValue.identity == fileIdentity }
                        )
                        .padding(12)
                        HStack {
                            Text("Locks").font(.caption).foregroundStyle(.secondary)
                            ForEach(EditingConstraint.allCases, id: \.self) { constraint in
                                Toggle(
                                    constraint.rawValue,
                                    isOn: Binding(
                                        get: { store.locks.contains(constraint) },
                                        set: { store.setLock(constraint, isLocked: $0) })
                                )
                                .toggleStyle(.button)
                                .accessibilityLabel("Lock \(constraint.rawValue)")
                                .accessibilityIdentifier("constraint-\(constraint.rawValue.lowercased())")
                            }
                        }
                        .controlSize(.small)
                        .disabled(store.isWorking || store.snapshot == nil)
                        .padding(.horizontal, 12).padding(.bottom, 8)
                        Toggle(
                            "Move Origin",
                            isOn: Binding(get: { store.isMovingOrigin }, set: { store.setMovingOrigin($0) })
                        )
                        .toggleStyle(.button)
                        .disabled(store.isWorking || store.snapshot?.origin == nil || store.isSelectingRigEdges)
                        .help("Drag the origin marker; Escape cancels. Node picking resumes when this mode is off.")
                        .padding(.horizontal, 12).padding(.bottom, 8)
                        ReferenceImageControls(
                            store: store, actions: referenceImageActions, composition: $referenceComposition,
                            isImporting: $isImportingReferenceImage, completeImport: finishReferenceImageImport
                        )
                        .padding(.horizontal, 12).padding(.bottom, 8)
                        EditorDocumentDropControl(isOpening: isOpeningDroppedDocument, open: openDroppedDocument)
                            .padding(.horizontal, 12).padding(.bottom, 8)
                        Divider()
                        canvasWithGetStarted
                    }
                    .frame(minWidth: 300)
                    // Without a mesh nothing in the preview stretches, and the split view would shrink to fit it.
                    preview.frame(minWidth: 240, idealWidth: 320, maxHeight: .infinity, alignment: .top)
                }
                Divider()
                HStack {
                    Text("\(store.snapshot?.nodes.count ?? 0) nodes")
                    Spacer()
                    if store.isWorking {
                        ProgressView().controlSize(.small)
                        Text("Applying edit…")
                    } else {
                        Text(
                            store.isMovingOrigin
                                ? "Drag the origin marker · Escape cancels · Axis locks apply"
                                : "Drag empty canvas to select · Shift-drag to add · Drag nodes to move")
                    }
                }
                .font(.caption).foregroundStyle(.secondary).padding(10)
            }
        }
    }

    private var referenceImageActions: EditorReferenceImageActions? {
        let fileIdentity = file.identity
        let source = $file
        let ownsWindow: @MainActor () -> Bool = { source.wrappedValue.identity == fileIdentity }
        guard !isImportingReferenceImage, referenceComposition == nil,
            let admit = store.referenceImageActionAdmission(fileIdentity: fileIdentity, ownsWindow: ownsWindow)
        else { return nil }
        return EditorReferenceImageActions(
            canClearArtwork: store.canClearReferenceArtwork, canRemove: store.hasReferenceImage
        ) { action in
            guard admit(), !isImportingReferenceImage, referenceComposition == nil else { return }
            switch action {
            case .compose:
                guard let target = store.referenceCompositionTarget else { return }
                referenceComposition = ReferenceCompositionPresentation(target: target)
            case .importImage:
                guard let request = store.chooseReferenceImage(fileIdentity: fileIdentity) else { return }
                referenceImageImportRequest = request
                admitReferenceImageImport = admit
                isImportingReferenceImage = true
            case .clearArtwork:
                store.clearReferenceArtwork()
            case .remove:
                guard store.hasReferenceImage else { return }
                store.removeReferenceImage()
            }
        }
    }

    private func finishReferenceImageImport(_ result: Result<URL, Error>) {
        let request = referenceImageImportRequest
        defer {
            referenceImageImportRequest = nil
            admitReferenceImageImport = nil
        }
        guard let request else { return }
        guard admitReferenceImageImport?() == true else {
            store.cancelReferenceImageChoice(requestID: request)
            return
        }
        let source = $file
        store.finishReferenceImageChoice(
            requestID: request, result: result.map { [$0] },
            currentFileIdentity: { source.wrappedValue.identity })
    }

    private var canvasWithGetStarted: some View {
        let identity = file.identity
        let source = $file
        let actions = EditorGetStartedActions(
            store: store, fileIdentity: identity, ownsWindow: { source.wrappedValue.identity == identity })
        return CanvasProfilePanes(
            store: store, showSelectionProperties: selectionPropertiesAction, focusControl: canvasFocus,
            previewCamera: previewCameraActions
        )
        .overlay(alignment: .bottom) {
            if let actions {
                EditorGetStartedCard(actions: actions, openDocument: openDocument) { target in
                    guard referenceComposition == nil else { return }
                    referenceComposition = ReferenceCompositionPresentation(target: target)
                }
                .padding(12)
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            guard source.wrappedValue.identity == identity, referenceComposition == nil,
                let drop = EditorCanvasDrop(urls: urls, acceptsReference: actions != nil)
            else { return false }
            switch drop {
            case .reference(let images):
                guard let presentation = actions?.referenceDrop(images) else { return false }
                referenceComposition = presentation
                return true
            case .document(let document):
                return openDroppedDocument(document)
            }
        }
    }

    private func openDroppedDocument(_ drop: EditorDocumentDrop) -> Bool {
        guard !isOpeningDroppedDocument else { return false }
        isOpeningDroppedDocument = true
        Task {
            defer { isOpeningDroppedDocument = false }
            await drop.open(
                using: { url in
                    _ = try await NSDocumentController.shared.openDocument(withContentsOf: url, display: true)
                },
                reportError: { NSApp.presentError($0) })
        }
        return true
    }

    private func openDocument() { NSDocumentController.shared.openDocument(nil) }

    private var inspectorContent: some View {
        let visibility = $inspectorPresentation.isPresented
        let section = $inspectorPresentation.section
        return VStack(spacing: 0) {
            Picker("Inspector section", selection: $inspectorPresentation.section) {
                ForEach(EditorInspectorSection.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented).labelsHidden().padding(10)
            Divider()
            if inspectorPresentation.section == .animations {
                AnimationPanel(
                    store: store, fileIdentity: file.identity, wavDestinations: exportDestinations,
                    documentSourceURL: sourceURL)
            } else {
                NodeInspector(store: store, rigInspectorDocumentID: $rigInspectorDocumentID) {
                    visibility.wrappedValue && section.wrappedValue == .selection
                }
            }
        }
    }

    private var restPreviewActions: EditorRestPreviewActions? {
        #if MOTE3D_EXPERIMENTAL_GENERATED_RIG
            let presentation = restPreview.presentationRevision
            let document = store.snapshot?.documentIdentity
            let revision = restPreview.currentRevision
            return EditorRestPreviewActions(
                isCurrent: { [weak restPreview, weak store] in
                    store != nil && store?.snapshot?.documentIdentity == document
                        && restPreview?.presentationRevision == presentation
                },
                mode: { [weak restPreview] in restPreview?.presentation ?? .model },
                setMode: { [weak restPreview] in restPreview?.setPresentation($0) },
                showsModel: { [weak restPreview] in restPreview?.showsModel == true },
                setShowsModel: { [weak restPreview] in restPreview?.showsModel = $0 },
                showsBones: { [weak restPreview] in restPreview?.showsBones == true },
                setShowsBones: { [weak restPreview] in restPreview?.showsBones = $0 },
                showsWeights: { [weak restPreview] in restPreview?.showsWeights == true },
                setShowsWeights: { [weak restPreview] in restPreview?.setShowsWeights($0) },
                canRevealSelectedJoint: { [weak restPreview] in
                    guard let revision, let restPreview else { return false }
                    return restPreview.currentRevision == revision
                        && restPreview.hierarchyDisclosure.revision == revision
                        && restPreview.hierarchyDisclosure.selectedIndex != nil
                },
                revealSelectedJoint: { [weak restPreview] in
                    guard let revision else { return }
                    restPreview?.revealSelectedJoint(revision: revision, presentationRevision: presentation)
                })
        #else
            return nil
        #endif
    }

    private var previewCameraActions: EditorPreviewCameraActions {
        #if MOTE3D_EXPERIMENTAL_GENERATED_RIG
            let mode = restPreview.presentation
            let presentation = restPreview.presentationRevision
            if mode == .generatedRest {
                let revision = restPreview.currentRevision
                return EditorPreviewCameraActions(
                    canMove: restPreview.canMoveCamera, supportsAutomaticOrbit: false,
                    isCurrent: { [weak restPreview] in
                        restPreview?.presentationRevision == presentation && restPreview?.currentRevision == revision
                    },
                    move: { [weak restPreview] in restPreview?.move($0, revision: revision) },
                    fit: { [weak restPreview] in restPreview?.fit(revision: revision) })
            }
            return EditorPreviewCameraActions(
                canMove: store.canMovePreviewCamera,
                isCurrent: { [weak restPreview, weak store] in
                    restPreview?.presentationRevision == presentation && store?.canMovePreviewCamera == true
                },
                move: { [weak store] in store?.movePreviewCamera($0) },
                fit: { [weak store] in store?.fitPreviewCamera() },
                wheelZoom: { [weak store] in store?.zoomPreviewFromCanvas(step: $0) },
                beginDrag: { [weak previewFocus] in previewFocus?.beginCanvasDrag() })
        #else
            return EditorPreviewCameraActions(
                canMove: store.canMovePreviewCamera,
                isCurrent: { [weak store] in store?.canMovePreviewCamera == true },
                move: { [weak store] in store?.movePreviewCamera($0) },
                fit: { [weak store] in store?.fitPreviewCamera() },
                wheelZoom: { [weak store] in store?.zoomPreviewFromCanvas(step: $0) },
                beginDrag: { [weak previewFocus] in previewFocus?.beginCanvasDrag() })
        #endif
    }

    private var previewDisplayActions: EditorPreviewDisplayActions {
        #if MOTE3D_EXPERIMENTAL_GENERATED_RIG
            let presentation = restPreview.presentationRevision
            if restPreview.presentation == .generatedRest {
                return EditorPreviewDisplayActions(
                    isCurrent: { [weak restPreview] in restPreview?.presentationRevision == presentation },
                    wireframe: { [weak restPreview] in restPreview?.isWireframe == true },
                    setWireframe: { [weak restPreview] in restPreview?.isWireframe = $0 })
            }
            return EditorPreviewDisplayActions(
                isCurrent: { [weak restPreview, weak store] in
                    restPreview?.presentationRevision == presentation && store != nil
                },
                wireframe: { [weak store] in store?.isWireframe == true },
                setWireframe: { [weak store] in store?.isWireframe = $0 },
                modelColors: { [weak store] in store?.showsPreviewColor == true },
                setModelColors: { [weak store] in store?.showsPreviewColor = $0 })
        #else
            return EditorPreviewDisplayActions(
                isCurrent: { [weak store] in store != nil },
                wireframe: { [weak store] in store?.isWireframe == true },
                setWireframe: { [weak store] in store?.isWireframe = $0 },
                modelColors: { [weak store] in store?.showsPreviewColor == true },
                setModelColors: { [weak store] in store?.showsPreviewColor = $0 })
        #endif
    }

    private var previewWireframe: Binding<Bool> {
        let actions = previewDisplayActions
        return Binding(get: { actions.isWireframe }, set: { actions.setWireframe($0) })
    }

    private var toolbarFitAction: @MainActor () -> Void {
        #if MOTE3D_EXPERIMENTAL_GENERATED_RIG
            let mode = restPreview.presentation
            let presentation = restPreview.presentationRevision
            let revision = restPreview.currentRevision
            return { [weak restPreview, weak store] in
                guard restPreview?.presentationRevision == presentation else { return }
                if mode == .generatedRest { restPreview?.fit(revision: revision) } else { store?.fit() }
            }
        #else
            return { [weak store] in store?.fit() }
        #endif
    }

    private var preview: some View {
        VStack(spacing: 0) {
            #if MOTE3D_EXPERIMENTAL_GENERATED_RIG
                Picker(
                    "Preview mode",
                    selection: Binding(get: { restPreview.presentation }, set: { restPreview.setPresentation($0) })
                ) {
                    ForEach(GeneratedRigPreviewSession.Presentation.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented).padding(10)
                if restPreview.presentation == .generatedRest {
                    if let snapshot = store.snapshot {
                        ScrollView {
                            GeneratedRigPreview(
                                store: store, request: GeneratedRigPreviewRequest(snapshot: snapshot), isWorkspace: true
                            )
                            .padding(12)
                        }
                    } else {
                        MeshPreviewPlaceholder(message: "Open a document to inspect a generated rest rig.")
                    }
                } else {
                    modelPreview
                }
            #else
                modelPreview
            #endif
        }
    }

    private var modelPreview: some View {
        let draftMesh = store.componentColorDraftMesh
        let draftRevision = store.componentColorDraftRevision
        let displayingDraft = draftMesh != nil
        let draftStatus =
            store.componentColorDraftPreviewMessage
            ?? (displayingDraft ? "Solid color draft · Apply to keep" : nil)
        let rendererAttempt = store.previewRendererAttemptID
        let retryPreview = store.previewRetryAction()
        let failureNotice =
            displayingDraft
            ? nil
            : EditorPreviewFailureNotice(
                rendererError: store.renderError, generationError: store.previewState.errorMessage,
                hasMesh: store.mesh != nil)
        return VStack(spacing: 0) {
            HStack {
                Text("Mesh preview").font(.headline)
                Spacer()
                if let draftStatus {
                    Text(draftStatus).font(.caption).lineLimit(1).help(draftStatus)
                        .accessibilityLabel("Color draft preview: \(draftStatus)")
                }
            }.padding(12)
            Divider()
            if let failureNotice, failureNotice.isUnavailable {
                ContentUnavailableView {
                    Label(EditorPreviewFailureNotice.unavailableTitle, systemImage: "cube.transparent")
                } description: {
                    Text(failureNotice.issue)
                } actions: {
                    Button("Retry Preview") { retryPreview?() }
                        .disabled(retryPreview == nil)
                }
                .frame(maxHeight: .infinity)
            } else if let mesh = draftMesh ?? store.mesh {
                let materialRevision = store.materialViewportRevision
                MeshViewport(
                    mesh: mesh, isWireframe: store.isWireframe, cameraReset: store.cameraReset,
                    meshRevision: displayingDraft ? -draftRevision : materialRevision,
                    materials: displayingDraft ? nil : store.materialContent,
                    cameraCommand: store.previewCameraCommand, showsColor: displayingDraft || store.showsPreviewColor,
                    automaticallyOrbits: store.isPreviewAutomaticallyOrbiting,
                    onMaterialError: {
                        if !displayingDraft, store.componentColorDraftMesh == nil,
                            store.previewRendererAttemptID == rendererAttempt
                        {
                            store.materialsFailed($0, revision: materialRevision)
                        }
                    },
                    onMaterialRendered: {
                        if !displayingDraft, store.componentColorDraftMesh == nil,
                            store.previewRendererAttemptID == rendererAttempt
                        {
                            store.materialsRendered(revision: materialRevision)
                        }
                    }
                ) { error in
                    if displayingDraft {
                        store.colorDraftRenderFailed(error, revision: draftRevision)
                    } else if store.componentColorDraftMesh == nil {
                        store.reportPreviewRendererError(error, attemptID: rendererAttempt, revision: materialRevision)
                    }
                }
                .withCanvasWheelZoom(store.canvasWheelZoom)
                .withFocusTarget(previewFocus)
                .focusedSceneValue(\.editorPreviewFocus, previewFocus)
                .accessibilityLabel(displayingDraft ? "3D solid color draft preview" : "3D mesh preview")
                .accessibilityHint(MeshViewport.keyboardCameraHelp)
                Group {
                    if store.isUpdatingMaterials {
                        ProgressView("Updating materials…").controlSize(.small).padding(8)
                    }
                    if let issue = store.materialIssue {
                        let retryMaterials = store.materialRetryAction()
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Showing geometry without materials", systemImage: "exclamationmark.triangle")
                            Text(issue).textSelection(.enabled)
                            Button("Retry Materials") { retryMaterials?() }
                                .disabled(retryMaterials == nil)
                        }
                        .font(.caption).padding(8)
                    }
                    if store.previewState.isStale {
                        Label("Showing last valid mesh", systemImage: "exclamationmark.triangle")
                            .font(.caption).padding(8)
                    }
                    if let failureNotice {
                        Text(failureNotice.staleMessage).font(.caption).padding(8)
                        Button("Retry Preview") { retryPreview?() }
                            .disabled(retryPreview == nil).padding(.bottom, 8)
                    }
                }
                .opacity(displayingDraft ? 0 : 1)
                .accessibilityHidden(displayingDraft)
                .allowsHitTesting(!displayingDraft)
                Text("\(mesh.triangleCount) triangles · Drag to orbit · Scroll to zoom")
                    .font(.caption).foregroundStyle(.secondary).padding(8)
                if !displayingDraft, store.isGenerating {
                    ProgressView("Updating preview…").controlSize(.small).padding(8)
                }
                if !displayingDraft, let warning = store.previewCompatibilityWarning {
                    Text(warning).font(.caption).padding(8)
                }
            } else if store.isGenerating {
                Spacer()
                ProgressView("Generating mesh…")
                Spacer()
            } else {
                MeshPreviewPlaceholder(message: store.snapshot?.previewEmptyDescription)
            }
            if let issue = store.previewSourceIssue {
                Divider()
                PreviewDiagnosticNotice(kind: .source, message: issue.message)
            }
            if let issue = store.previewCacheStatistics?.cacheIssue {
                Divider()
                PreviewDiagnosticNotice(kind: .cache, message: issue.message)
            }
        }
        .onChange(of: failureNotice) { _, notice in
            if let announcement = notice?.announcement(isKeyWindow: exportDestinations.hasActiveDocumentWindow) {
                AccessibilityNotification.Announcement(announcement).post()
            }
        }
    }
}
