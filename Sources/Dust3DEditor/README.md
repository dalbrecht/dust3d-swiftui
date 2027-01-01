# Dust3D Editor

Separate macOS 14+ SwiftUI document app. Run from the repository root with
`./script/build_and_run.sh --editor`, or package with `--editor --build-only`.

For a headless source save, pass one `.ds3` archive and one or more `.ds3`
outputs to the editor executable. `-o` and `-output` are interchangeable.

```sh
Dust3DEditor input.ds3 -o copy.ds3 -output second-copy.ds3
Dust3DEditor input.ds3 -paste-xml fragment.xml -o edited.ds3
Dust3DEditor -paste-xml fragment.xml -o new.ds3
```

The command validates and prepares one archive before opening any windows. It
preserves exact bytes for a plain copy and applies a single Qt XML fragment to
the source or a new document before saving. When `-paste-xml` is repeated,
the last fragment is applied, as in Qt. Up to 64 distinct destinations
are allowed. Destinations must be separate from the inputs and cannot be symbolic
links. The command processes destinations in argument order and replaces individual
archive files atomically. A failed destination is reported and the command continues
with later destinations.

The editor CLI exports procedural geometry to `.obj` and textured geometry to
`.fbx`. Use `--geometry-fbx output.fbx` to export geometry only or
`--textured-fbx output.fbx` to request the textured mode explicitly. Textured FBX also
includes the rig when the document has an animation for it.
A `.glb` destination includes baked textures, plus the rig and its animations when the
document has them. Animations made for another rig are left out and named. Imported
models are still refused with an error. Exit status `0` means all outputs
succeeded, `1` means an input or output failed, and `2` means a usage or path
preflight error.

Use `-list-rigs` to print the authored XML rig catalog. As in Qt, it takes
precedence over document and export arguments and writes only to standard output.

Open an existing `.ds3`, select a node in the list or canvas, drag it in Front
(X/Y) or Side (Z/Y), or edit X/Y/Z/radius and press Apply. Undo/redo operates on
committed edits. Native document scenes provide Open, Save, Save As and unsaved
close handling. Each window has independent state. Locked/hidden parts cannot
be changed. The mesh preview uses the same Qt-free engine and Metal renderer as
the standalone viewer.

New documents start empty. Use the + menu to Add Node (extend the selected node
outward from a chain endpoint) or New Part. Connect to… and Disconnect edit edges in the
selected node’s inspector. Delete Node removes its incident edges in one undo
step. Part locks and visibility are enforced. Connect accepts editable endpoints across parts, retaining the selected node’s part settings and consuming the target part’s leaf settings. Undo restores both parts. Interior nodes, duplicate/self edges, unsupported branches and cyclic linked profiles are rejected. Full modeling inspectors remain later milestones. Unsupported mesh assets remain preserved
even when the preview cannot display them. The standalone viewer remains read-only.

Development: `make ci`. No Qt dependency, hand-maintained Xcode project or extra
Swift package is required beyond the existing pinned engine dependency.

Expand Rig settings in the inspector to choose a saved template or edit the head-bone
eyelid flag. Each change is undoable and is included when you save the document.
Unsupported templates remain unchanged until you choose a replacement. Direct
settings changes keep the ordinary mesh/material preview intact. The generated rest
preview shows bones and weights, and the Animations inspector plays clips on the
matching rig. Native interaction acceptance remains pending; see
[ADR 0178](../../docs/adr/0178-default-rig-and-animation.md) and [ADR 0094](../../docs/adr/0094-native-stored-rig-settings.md).

Quit the editor normally before using the run script again; it refuses to kill a
running editor with potentially unsaved document edits. `--build-only` does not launch.

Use the canvas Locks controls or Canvas menu to lock X, Y, Z or Radius.
Command-Option-X/Y/Z/R toggles the corresponding lock. Locks constrain new
coordinate/radius edits and the drag preview; they do not block undo/redo or
node creation/deletion. Locking an inspector field resets its unapplied draft.
Settings belong to the current window and are not saved in the `.ds3` archive.

Graph selection is transient and per window, with independent explicit node and edge sets. Command-click toggles membership; Shift-click or Shift-marquee adds. Command-Option-click removes a node or edge, and Command-Option-marquee subtracts intersecting picks while retaining other selection. Unselected hits remain unselected; subtraction never starts a node drag. A marquee selects visible node centers and intersecting native edge strokes, including crossing edges whose endpoints lie outside the box. Edit → Select All selects the full graph; Canvas → Select All Nodes (Command-Shift-A) remains node-only. Most transforms and endpoint drags use the deduplicated union of explicit nodes and selected-edge endpoints; X/Z exchange, copy and node reduction use explicit nodes only. Read-only graph elements remain inspectable but mutation availability enforces editability. Physical modifier/keyboard and VoiceOver acceptance remain separate from hosted tests.

Canvas and inspector transform menus provide Front/Side quarter turns, X/Y/Z flips, and X/Z exchange. Rotations/flips honor movement locks; X/Z exchange ignores axis locks, matching Qt, and requires explicit editable nodes. Reverse Selected Edges uses explicit selected edges. Reverse Edges Between Selected Nodes remains a separately named convenience using endpoint membership. Batch midpoint insertion captures original selected edges, allocates distinct identities in UUID order, and commits one undo step; new segments are outside the captured selection.

Disconnecting edges or deleting nodes now splits affected parts into connected groups in the same undo step, keeping generated pieces previewable and copying part/component metadata. The largest group keeps the original identity; other groups receive fresh UUIDs. Connect can rejoin editable endpoints across those parts. Add Node is disabled for interior/read-only nodes or multiple selection; New Part remains independently available. See [splitting verification](../../docs/part-splitting-verification.md).

See [joining verification](../../docs/part-joining-verification.md) for source-settings semantics, namespace/metadata coverage and native save/reopen evidence.


Use Edit → Cut/Copy/Paste (Command-X/C/V), or the inspector Clipboard menu, to transfer explicit nodes between windows. Command-A selects field text while editing and the full graph otherwise; Canvas → Select All Nodes retains Command-Shift-A. Native fields keep normal clipboard behavior. Copy includes induced edges between copied nodes without changing history. Mixed Cut copies explicit editable nodes, then removes those nodes and explicit selected edges in one undo step; edge-only Cut is disabled. Invalid/read-only selected edges block Cut before clipboard replacement, and failed clipboard registration leaves the document unchanged.

Paste uses fresh graph identities, retains part/component style, known profile dependencies and all embedded assets, and selects only explicitly copied nodes. Disconnected copied groups become separate parts in the same undo step, including new readonly copies. Existing readonly parts cannot be modified by construction plans. Initial same-document paste moves 0.04 on Y/Z; external paste starts at original coordinates. Repeated pastes advance another 0.04, and Open resets this transient placement state. Undo/redo preserves committed IDs/bytes; selection and placement remain transient.

The native clipboard format includes **all embedded source assets**, because opaque fields may reference them, and may be large. Same-name incompatible destination assets reject atomically. It currently transfers between native editor windows/apps using a private versioned type; Qt snapshot-text clipboard interchange is a separate adapter task. `.ds3` save/open remains the document interchange path. See [native clipboard verification](../../docs/native-clipboard-verification.md) for tests and native save/reopen evidence.

Node Paste uses the system’s asynchronous PasteButton/Core Transferable API, with the clipboard type exported by the generated Info.plist. The document actor validates the delivered data. For isolated packaging checks, use `DUST3D_APP_OUTPUT_DIR=/private/tmp/dust3d-package-qa ./script/build_and_run.sh --editor --build-only`; this keeps the default app bundle intact.

Preview generation retains the last successful mesh during updates and generation failures, labels it as stale, and shows the original failure with Retry Preview. Edits, undo/redo and saving remain available; retry only regenerates derived output. Empty documents and replacement documents clear retained geometry. Renderer errors remain separate because a failed Metal view cannot display retained geometry. See [the preview state decision](../../docs/adr/0013-resilient-editor-preview.md).

Click an edge in Front or Side view to replace graph selection; Command toggles and Shift adds without discarding other explicit picks. Selected edges use accent strokes. The Edges sidebar uses native buttons, selected checkmarks and named Add/Remove accessibility actions, including edges collapsed in a projection. A single edge-only selection shows its inspector; multiple edges or mixed picks show shared batch controls. Reverse/midpoint use explicit edges, Reduce uses explicit nodes, and Delete combines both sets atomically. Read-only/hidden endpoints remain inspectable but cannot be changed. Removing edges retains unrelated nodes and splits affected parts in the same undo step.

Inspector Reset discards the native formatter’s text buffer as well as resetting numeric drafts. Blank/invalid text therefore returns to the selected node’s stored values without dirtying the document or creating undo history.

The SwiftPM `Dust3DEditorTests` target hosts native views in an offscreen AppKit window. It runs with `make ci` or `./script/swift.sh test --filter InspectorResetTests` on a macOS WindowServer session. The numeric Reset regression edits real native field text and invokes the shared Reset action, checking displayed output and document/history independence. No external UI automation permission is required.

Use **Reference Image → Import Reference Image…** for PNG/JPEG/BMP/GIF/TIFF. ImageIO reads/converts off the UI actor and applies orientation; animated/multipage inputs use their first frame. Inputs and encoded PNG output are limited to 32 MiB, dimensions to 8192 per side and pixel count to 16,777,216. Import and Remove are undoable; Show and Opacity affect only this window. Existing canvas.png bytes are decoded for display without rewriting them, and malformed/oversized assets show an error while remaining saveable/removable.

The canvas now uses Qt's image-height-normalized, positive-Y-down coordinates, with the complete reference at X/Z 0…width/height and Y 0…1. Fit includes visible nodes and the image; front/side clockwise transforms follow screen direction. This corrects the prototype's earlier Y-up canvas without changing stored coordinates. Import a precomposed turnaround image; the native composer adds independent Front/Side cropping and composition; final workflow acceptance is recorded below. Origin tools have separate verification records. See [the decision](../../docs/adr/0016-native-reference-images.md).

The Parts sidebar includes hidden, locked, disabled and empty parts. Select one to rename its legacy part name, toggle canvas visibility, lock geometry edits, disable its mesh contribution or select its nodes. Component names stay independent. Metadata changes are undoable; selection is transient. Controls remain available to restore inactive parts. See [native verification](../../docs/part-controls-verification.md).

Transform Selected Nodes includes explicit Front X/Y and Side Z/Y local-center alignment on either or both axes. The mean uses editable selected nodes only; axis locks apply, other coordinates/radii remain unchanged and each action is one undo step. Empty/single/readonly/already-aligned selections preserve history. Global-origin alignment remains pending. See [verification](../../docs/local-alignment-verification.md).

Expand Document Origin in the inspector to edit X/Y/Z, Apply Origin or Reset Draft. Position locks apply; missing/unsupported values need an explicit complete origin with unlocked position axes. Origin edits regenerate mesh placement while retaining document nodes. Transform Selected Nodes also offers six Front/Side alignments to that stored origin, disabled when unavailable. Zero is valid and no automatic settlement occurs. See [verification](../../docs/native-origin-verification.md); marker/dragging tools remain pending.

A noninteractive Origin scope marks the supported stored coordinates in Front/Side; it does not intercept node picking. Fit includes the origin, visible nodes and reference image. Origin edits/Undo/Redo recompute canvas bounds while preserving the mesh camera; explicit Fit retains its camera reset. See [verification](../../docs/origin-marker-verification.md).

Enable Move Origin in the canvas or Canvas menu, then drag the scope marker in Front or Side. Axis locks apply; radius/part locks do not. Release commits one undo step and exits the mode. Escape cancels without saving. Node picking remains available with mode off. Plane/viewport changes, Fit, other operations, replacement and close cancel drafts. Numeric Document Origin fields remain the keyboard alternative. See [verification and remaining pointer QA](../../docs/origin-dragging-verification.md).

Document Origin and the Canvas menu provide **Center Origin on Model**. It centers every node's radius bounds, including hidden/locked/disabled parts, independently of selection or reference image; empty models target zero. Axis locks apply and unavailable origins require unlocked axes. One centering operation is one undo step; opening/saving never implicitly settles the origin. See [verification](../../docs/origin-settlement-verification.md).

Deleting the last node of a part now removes its empty owner in the same undo step. Unrelated empty/template parts and all embedded assets remain preserved; linked cut-face profiles fall back to inherited/default shapes when their owner is deleted. Nested/unknown component content is retained. The final geometry deletion clears the preview without a generation error. Undo restores the complete original archive. See [verification](../../docs/empty-part-cleanup-verification.md).

Reference-image cache completions do not refit an absent image or cancel a new origin draft. Actual removal fits immediately, and restored cached images fit when they reappear. Loading UI is shown only for a real asset. Development tests inject `ReferenceImageServing` to control completion ordering without changing the production actor/codec; see [race verification](../../docs/reference-image-completion-verification.md).

Rotate Around Selected Node provides four Front/Side quarter turns with exactly one editable pivot and a supported stored origin. The pivot stays fixed; traversal starts away from its neighbor nearest the origin in 3D. Axis/part locks apply, and each effective action is one lossless undo step. See [verification](../../docs/descendant-rotation-verification.md) for cycle/tie semantics and intentional Qt differences.

Qt clipboard text uses bounded UTF-8 canvas XML. Native Copy offers richer native data first and a graph-only text fallback; plain text cannot transfer embedded asset bytes or distinguish selected nodes from profile dependencies. Paste validates and remaps the graph in one undo step. See [verification and pending native/Qt acceptance](../../docs/qt-clipboard-verification.md).

The reference composition raster foundation crops orientation-normalized images, centers Front/Side profiles on a white 512-pixel-high canvas, and encodes bounded PNG off the UI thread. The editing workflow below adds transient sources/crops and atomic Apply/Cancel; broader parity acceptance remains #56. See [foundation verification](../../docs/reference-composition-foundation-verification.md).

Choose Reference Image → Compose Reference Image to import Front/Side sources, edit X/Y/Width/Height in pixels or drag a new crop rectangle, mirror Side, swap profiles and inspect the white turnaround preview. Use Full Image resets the crop, including invalid field drafts. Original source pixels remain transient. Use Existing Image as Front treats the stored flattened canvas as one source.

Cancel discards drafts. Apply replaces canvas.png, optionally sets the image-relative origin with axis locks, and creates one undo step. The composer rejects a document or lock change made since opening; reopen it rather than overwriting newer state. Invalid input, active crop gestures and pending previews disable Apply. See [workflow verification and remaining native acceptance](../../docs/reference-composition-workflow-verification.md).


For an editor build that includes #248, its installed bundle executable accepts
`--write-recovery-copies PID`, using the exact PID from the verified runtime launch
record. Bundle identity alone does not distinguish two running instances. For example,
replace `12345` with the verified receiving PID:

```sh
/path/to/Dust3DEditor.app/Contents/MacOS/Dust3DEditor --write-recovery-copies 12345
```

This requests private copies of
accepted open documents under `~/Library/Application Support/<bundle-id>/RecoveryCopies`.
Compare both the printed UUID and PID with the version-2 `latest-recovery.json`; dispatch alone is not
proof of completion. Busy windows report failure, other copies continue, and original
files and undo history are unchanged. Limits are 16 windows, 4096 retained files,
256 MiB of retained archives and a separate 64 KiB receipt. Nothing is pruned
automatically; atomic staging can temporarily require an additional snapshot's space.
Collect the latest receipt before issuing another request, because later requests
replace it. Untargeted requests are rejected. This requires a responsive app and
cannot retrofit an older running executable.
See [ADR 0093](../../docs/adr/0093-bounded-editor-recovery-copies.md) for verification limits.

If a composition sheet cannot be controlled through accessibility, run a build supporting the version-2 channel with `--cancel-reference-composition PID`,
using the exact verified receiving PID (replace `12345` below):

```sh
/path/to/Dust3DEditor.app/Contents/MacOS/Dust3DEditor --cancel-reference-composition 12345
```

This posts only to the version-2 channel; older binaries do not receive it, and
other processes sharing the bundle ID reject it. The printed UUID acknowledges
dispatch only: confirm the target process's recovery log or visible sheet state.
A busy Apply refuses cancellation and never falls back to another document's sheet.
Do not use an older argument-free executable as a fallback around protected data.

This requests cancellation of only the most recently opened composition draft in running instances with that bundle identity and login session. It does not launch an editor window, save, close documents or accept file paths. It refuses to cancel during Apply and never falls back to an older sheet. The request uses a local distributed notification; shell sandbox restrictions can block delivery, and the printed request message is not an acknowledgement. Verify that the sheet closed before continuing. Run the executable inside the same app bundle as the target editor; the plain SwiftPM binary lacks a bundle identity.


Native save serialization rejects an in-progress edit or an obsolete value snapshot with retry guidance. Wait for Applying edit to finish, then save again. The toolbar is unavailable during primary edits; the standard File menu, Save As, Duplicate, Rename, Move To, versions and sharing remain native. No save token is encoded into `.ds3`. See [save snapshot verification](../../docs/native-save-snapshot-verification.md) for concurrency guarantees and remaining filesystem acceptance.

The Components sidebar follows stored hierarchy order and supports group collapse, keyboard/list selection and an independent component-name inspector. Apply Name or Return commits one undoable name edit; Reset Name restores the current stored name. Inspect Linked Part opens existing part controls without renaming the part. Component selection and collapse stay local to the window. Unsupported hierarchy diagnostics preserve their original cause while graph editing/save remain available. Grouping/reordering and modifiers follow separately; see [ADR 0032](../../docs/adr/0032-native-component-tree-selection.md).

Select a component and use Reorder Component in its inspector to move it Up/Down or to the Top/Bottom of its current siblings. Boundary commands are disabled. Reordering retains its subtree and selection, regenerates the mesh and is one undo step. Part visibility/lock/disabled flags do not block ordering, matching upstream; this command does not reparent or group components.

Cmd-click component rows to select multiple components. The Component tree actions menu also provides Select Only… for each selected component and Clear Component Selection, so reducing a selection does not depend on pointer modifiers. Use Component tree actions → Group Selected Components to wrap selected siblings in source order. Select one nonempty group and use Ungroup Selected Component to promote its retained child XML; its own settings are removed, and Undo restores them exactly. The single-component inspector and reorder menu require exactly one selected component. See [verification](../../docs/component-grouping-verification.md). Reparent controls follow separately.

Select one component and choose Move to Parent… in its inspector. Search names or IDs, select Document Root or an eligible group, then Move. Source descendants and the current parent are excluded. Cancel leaves the archive alone; Reset clears a stale choice after an edit. Moving appends the complete subtree in one undo step and regenerates the preview. See [verification](../../docs/component-reparent-verification.md).

Select one component to edit its Combine mode: Normal, Inversion or Uncombined.
Order affects boolean results. Each choice regenerates the preview as one undo
step, retaining the camera and selection. An unsupported source mode stays
explicitly unavailable until you choose a supported value.

The component inspector accepts Smoothing cutoff from 0 to 180 degrees. Apply
Cutoff (or Return) commits one undo step; Reset Cutoff discards unapplied text.
Apply zero for sharp edges. Invalid text produces a range diagnostic without
changing the document. Unsupported source cutoff values remain preserved until
you explicitly apply a valid replacement.

The part inspector now exposes Subdivided cross-section, Chamfered cross-section,
Rounded ends, Extra rings and Hard joins. Each choice uses one undo step and
regenerates the preview. Unsupported source values remain preserved until you
choose On or Off in an explicitly labeled menu. Extra rings default on; hard
joins affect intersections with other parts. Metadata controls do not unlock or
move source nodes.

Run `./script/render_editor_ui_qa.sh [output-directory]` from the repository to
export the actual part inspector at its 250-point production width, with known
and unsupported flags in light/dark appearances. A hidden test-owned AppKit
window renders native controls without desktop input or a product-app launch.
The tests also verify that rendering does not mutate document bytes or history.
Inspect the emitted PNGs for layout and clipping. Native interaction, menus,
keyboard, Save/Undo/Redo and GPU acceptance remain separate checks.

The part inspector also exposes Width scale and Thickness scale (0 through 2).
Apply or Return commits one scale change; Reset Draft discards unapplied text.
Unified deformation uses a toggle, or an explicit On/Off replacement menu for
unsupported metadata. Opening or rendering the inspector never repairs source
values silently. An unsupported numeric value can prevent core preview generation;
the original diagnostic and source bytes remain available until explicit repair.
The UI QA command also exports known/unsupported deformation sections.

Cross-section profile offers Quad, Pentagon, Hexagon and Triangle presets.
Expand Link profile to search other parts by name or exact ID; choosing a row
links immediately in one undo step. Duplicate names are distinguished by IDs,
with full details in help/accessibility labels. Cyclic dependencies are rejected.
Existing unresolved links remain visible until replaced, and unsupported source
metadata is not rewritten on read. Rotation is measured in half-turns from −1
to 1 (1 = 180°); Apply/Return commits it and Reset Draft discards unapplied text.
The UI QA command exports preset, unsupported, unresolved/resolved profile and
empty/populated chooser states. Native input and Qt differential checks remain
separate acceptance requirements.

Part role offers Model, Cross-section profile, Stitching line and Stitching loop
as one-step undoable choices. The role does not unlock, hide or move nodes.
Profile-only documents clear the joined mesh without a generation error while
retaining editable graph overlays. Stitching roles provide inputs for component
stitching; parameter controls and broader stitching acceptance remain separate
work. Unsupported source roles remain explicit until replacement.

Import GLB File embeds a model and makes the part an imported model in one undo
step. Replace GLB File swaps the model. The engine checks the file before the
document changes, and the preview names content it leaves out. See [ADR 0181](../../docs/adr/0181-part-model-import.md).

Group component inspectors expose stitching Front/Back/Side closed flags, Target
segments (0–100, zero automatic), Loop cap depth (0–2) and sharpness (0–1).
Each choice or numeric Apply/Return commits one undo step; Reset Draft discards
unapplied text. Unsupported metadata stays explicit until replacement, and drafts
reset on source/component/document identity changes. Line Side closed joins each
spline's own endpoints: closing a straight line produces a zero-area profile and
can fail generation. Use nondegenerate profiles. Loop caps use Back closed and
depend on profile orientation. These settings operate on stitching children in
the selected group.

`script/render_editor_ui_qa.sh` now also exports actual-width component inspector
and stitching controls with known/unsupported source values in light/dark modes.
The hidden-window renderer is shared by the part and component test suites.
These artifacts validate layout and byte/history preservation; native input,
VoiceOver, Save/Undo/Redo menu and GPU acceptance remain separate checks.

Stitching-loop parts expose Fill isolated loop interior. Known flags use a
toggle; unsupported source text stays explicit until On/Off replacement. Each
choice is one undo step. The inherited algorithm fills only closed loops not
already bordering a stitched surface: connected loops can retain the same mesh
while their metadata changes. Other part roles preserve the flag without
showing this control. The QA exporter covers on/off/unsupported loop controls
and the actual part inspector in light/dark appearances.

Clearing the only isolated loop fill now clears the preview successfully. The
reviewed core distinguishes successful no-geometry from a generation failure;
only that result clears retained geometry. Genuine failures keep the previous
mesh marked stale with the original diagnostic. Undo/redo can transition between
filled and empty previews, and obsolete empty completions cannot erase newer
output. A loaded empty preview explains the current document state instead of
prompting the user to open an already open file.

Wrapping controller methods dispatch typed mode, keep-children, scalar and whole
face-count commands through the existing actor session and serialized preview
service. Drafts reject nonfinite/out-of-range values before publication; semantic
no-ops preserve redo. Native wrapping inspector controls follow separately.
The core angle repair permits finite previews for previously rejected midpoint
openings and straight profiles. Genuine generation errors retain the previous
mesh as stale with the original diagnostic. See ADR 0050 and
`docs/wrapping-controller-verification.md`; topology cleanup remains core #14.

In the component inspector, select an unlinked group and choose Wrapping → Skin
or Cloth. Keep children controls source-part visibility; Target Faces accepts whole
counts from 64 to 20000. Numeric drafts show their range and commit with Apply or
Return; Reset Draft discards typed changes. Unsupported source values remain
preserved until explicitly replaced. Skin shows offset/smoothness; Cloth adds
drape, length, openings and thickness. Native interaction/GPU acceptance remains
pending; see `docs/native-wrapping-verification.md` for offscreen evidence and limits.


Surface finish adds Spots, Rosettes, Stripes, Patches and Mottled patterns, automatic
or opaque RGB ink, size, belly shading and generated wrinkle strength/size. Ink
picker/text changes remain drafts until Apply; Cancel invalidates old native picker
callbacks. Lighter belly applies only with a selected pattern. Drafts and queued
commands belong to the original document, component selection and constraints.
Unknown source text stays intact until explicitly replaced. None wrapping retains
its parameters. One edit is one Undo entry; save/reopen retains bytes and output.

Procedural baking and current GPU receipts determine the compatibility notice;
retained geometry warnings are combined with current accepted preparation causes.
Stale/failed preparation values cannot introduce old diagnostics. Repairing a
finish value retries missing/stale geometry, retaining its error until a current
result arrives. Offscreen pattern and generated-normal evidence uses bounded
reviewed fixtures; it does not establish broad Qt corpus, physical UI or VoiceOver
acceptance. Multi-group wrapping and textured export remain separate workflows. See ADR0135.

Skin/Cloth groups expose a Weights From picker for Own Children or another supported
group. The current source remains visible when missing or ineligible for new authoring;
choosing a replacement is explicit. Ancestors are eligible; the owner and descendants
are excluded. Imported opaque links remain preserved, although native authoring does
not yet offer unknown link kinds accepted by Qt. No usable target samples retains guide
weights; an existing target surface can still affect folds. Captured callbacks reject
selection, document and constraint changes. Geometry/source and material identities
advance together in one Undo entry. See ADR0137 for the source-audited acceptance scope
and the distinction between resolved Swift hints and complete transient donor ownership.

Generated previews use copied indexed meshes and UInt32 Metal triangle buffers.
Preview request identities, stale-failure retention, successful-empty clearing,
camera revision handling, document saving and undo history keep their existing
contracts. See [indexed rendering verification](../../docs/indexed-metal-verification.md).


Editor previews now use a bounded core session scoped to the open document. Retry
and unchanged components can reuse generated geometry; opening/replacing, clearing
or stopping a document releases its scope. Debouncing, stale-last-valid output
and successful-empty behavior remain intact. A cache-only failure shows its
original diagnostic below the preview while editing, undo and saving continue.
Cache state is transient and is never saved in the archive. See
[the lifecycle decision](../../docs/adr/0055-scoped-editor-preview-caches.md).

[Verification and remaining limits](../../docs/editor-preview-session-verification.md).

Model part inspectors expose Metallic, Roughness and Glow drafts. Return or Apply
commits one undo step; Escape or Reset Draft restores the current document value without
editing. Unsupported source values remain until explicit replacement. These
values are saved and now refresh the background baked-material preview.
See [material parameter verification](../../docs/part-material-verification.md).

Component color controls provide a native picker and a hex draft. Apply/Return
commits one undo step; Reset Draft/Escape restores the current source color.
Use Default Color removes the explicit attribute. Unsupported source values stay
unmodified until replacement/removal. RGB updates regenerate procedural colors;
alpha is saved and displayed through the baked-material transparency pass. Color-space conversion is
confined to the UI boundary. See [verification](../../docs/component-color-verification.md).

Material generation follows current ordinary geometry, with bounded 512/256/128
preview maps. Material-only edits, undo/redo, replacement and close invalidate
obsolete work. Failures retain ordinary geometry with the original diagnostic
and Retry Materials; baked output never changes document bytes or undo history.
See [native material verification](../../docs/native-material-viewports-verification.md)
for acceptance evidence and remaining transparency, AO and parity limits.

Component inspectors import PNG/JPEG/BMP/GIF/TIFF color images, choose retained
images and clear overrides. Preparation runs in the background and can be cancelled
with Cancel or Escape. PNG bytes stay unchanged; other formats use their first
encoded frame and convert to PNG. Each assignment is one undo step; clearing keeps
shared and unused assets. Limits and native acceptance are documented in
[native image workflow verification](../../docs/native-component-color-images-verification.md).

## Build diagnostics

The Help > Build Diagnostics window reports the source revision/digest, dirty state and exact core pin
embedded in the loaded executable, separately from process identity. The startup
capture remains fixed if an on-disk bundle changes. Use the canonical build wrapper
to embed metadata; direct SwiftPM builds show unavailable identity honestly.
See [ADR 0071](../../docs/adr/0071-immutable-runtime-build-identity.md).

Use `./script/build_and_run.sh --editor-qa --build-only` for the existing
`org.dust3d.editor.combine-qa` identity. QA packaging omits system preview providers
and uses separate default app/archive directories. All packaging modes refuse to
replace the exact target bundle while its executable is running; quit it normally
first so pending edits can be saved. Output overrides remain available for QA.

QA About titles and diagnostics headers use “Dust3D Editor QA.” Both `--logs` and
`--telemetry` capture the selected app’s logging subsystem, keeping canonical and
QA events separate even though their executables share a basename.

The wrapper verifies source identity again after SwiftPM finishes; rerun a build or
test if inputs changed during execution. Log modes wait for the live consumer’s
startup output before launching, with bounded readiness and explicit failures.
Stopping capture leaves the editor running.

Supported embedded GLB materials now use authored UVs and per-model samplers in the
editor preview, sharing the viewer's bounded imported renderer. Source/texture/base
factors, scalar PBR, alpha modes and sidedness follow ADR 0074. Material work remains
transient: current-frame progress/compatibility feedback, retry and revision checks
do not modify document bytes or undo. Existing procedural documents retain the
baked renderer. Imported atlas/baking, component-image overrides on imported faces,
additional maps/features, rendered file previews and textured exports remain open.
See [editor adoption](../../docs/adr/0075-imported-material-editor.md) and its
[verification limits](../../docs/imported-material-editor-verification.md).

For unattended native QA, stage the existing QA identity and use an explicit owned
local fixture with isolated restoration:

```sh
./script/build_and_run.sh --editor-qa --build-only
# Use the staged bundle path printed above.
python3 -B script/launch_editor_qa.py --app-bundle /absolute/path/Dust3DEditor.app --document /absolute/path/owned-model.ds3
```

The launcher requires `org.dust3d.editor.combine-qa`, checks the executable and
fixture paths, and uses Launch Services with process-local
`-ApplePersistenceIgnoreState YES`. Apple's documented testing option ignores
existing restoration data and redirects new restoration state and untitled
autosaves to temporary storage. It does not delete existing saved state or write
persistent defaults. Normal editor launches keep their existing behavior. Verify
the staged build provenance before launching; this helper does not attest to the
binary, fixture ownership, or the resulting window count. Do not rebuild or
replace a bundle while its process is running. Native single-document startup
acceptance remains pending; see [ADR 0099](../../docs/adr/0099-isolated-qa-launch.md).

The argument accepts one absolute `.ds3` path, bounded to 4096 UTF-8 bytes. It
opens once through `NSDocumentController`, suppressing the initial untitled/open
panel for that launch. Normal document coordination, Open, Save, undo and
unsaved-close prompts remain with the existing document scene. Invalid arguments
and file-open failures appear through normal native error presentation. The flag
is consumed at process startup; use standard Open for an already-running app.
No network listener, forced quit or alternate document state is introduced.

Native QA verified explicit `ImportedSurface.ds3` opening, ordinary Open of
`Capsule.ds3` afterward, and fresh-start New/Open in the regular bundle. Earlier
startup checks observed disabled picker controls; a later selected-file check
showed them becoming enabled when the native object preview completed. The role
of retained app state/registration and preview latency remains unconfirmed (#170).

Mixed imported/procedural documents now use the same source-aware material
preparation as the viewer. Pure imported surfaces retain authored UV/sampler
rendering; pure procedural documents retain legacy baking. The existing
revision-bound material state owns the selected representation, confirms the
current GPU frame, and retains ordinary geometry with original causes on failure.
Retry uses the exact snapshot. Stale results, stopped windows and empty documents
cannot restore obsolete source-baked materials.

Geometry edits and material-only edits retain camera/selection and exact undo,
redo and save/reopen behavior. Tests preserve imported GLB, procedural PNG and
opaque asset bytes in the mixed fixture and verify metallic-map refresh without
regenerating ordinary geometry. Native QA displays both textured surface kinds
(20 triangles). System-preview adoption, chart-isolated mipmaps (core #59),
textured export and broader M4 acceptance remain separate (#173, ADR 0083).

Preview scheduling retains one active backend operation and one latest waiting
archive per document scope, for at most eight waiting scopes. Replacement cancels
only that scope's predecessor and keeps its FIFO position. A ninth waiting scope
gets a typed backlog error; it can retry after capacity becomes available. Reset
and cancellation remove only matching waiting work. Scope cleanup has a separate
two-barrier metadata bound and runs before queued previews; cleanup errors remain
separate from document writes. Native generation
is still cooperatively cancellable and can continue until its algorithm returns.
See [the scheduling decision](../../docs/adr/0088-bounded-editor-preview-scheduling.md).
The per-document extension and current validation limits are in
[ADR 0114](../../docs/adr/0114-per-document-preview-scheduling.md).

## Edge bone assignment

Select an edge to edit its Bone assignment in the selection inspector. Enter an
exact name and press Return or Apply. Reset Draft/Escape restores the saved field;
Clear removes a saved assignment. Each applied change is one undo step. Both
endpoints must be editable. Names are stored intent: this build does not provide a
rigged preview, and the inspector states that limitation. Undo/redo and ordinary
open/save retain the assignments; native rig generation and weights remain M5 work.

The captured export workflow accepts an injected `DocumentExportFileService`.
Earlier builds had no export encoder or enabled Export command; #281 installs
the original procedural OBJ encoder described below. The workflow tags receipts by captured document
identity/revision and preserves history/source bytes; reload/stop cancel pending
work. ADR 0103 records native/scene/permission and responsiveness gates.

Animation store workflows explicitly query source-correlated metadata, retire
older requests on selection/reload/stop, and apply captured-source edits through
existing document history without regenerating static geometry. Optional list
errors remain isolated from modeling/Save. Native list controls and evaluation
remain pending; ADR 0106 records remaining acceptance and unchanged quarantines.

Use the Animations toolbar button (Command-Option-A), or choose Animations in the
right inspector, to inspect stored animation records. Select a row to rename,
duplicate or delete it. Duplicate suggests the stored name followed by `_copy`.
Rename and duplicate use an inline name field: Return
applies, Escape cancels, and a changed document disables the captured draft until
you cancel and select again. Accepted changes use document Undo/Redo and Save.
Native text editing retains its own undo and clipboard routing; graph clipboard
shortcuts are excluded from animation focus. Catalog-backed creation, type and parameter drafts are described below.
Animation evaluation, playback and audio remain pending. See [panel verification](../../docs/animation-panel-verification.md)
for owned offscreen evidence and the live keyboard/accessibility acceptance limits.


### Original procedural geometry export (#281, #286)

Choose File → Export OBJ Geometry… (Command-Shift-E), File → Export FBX
Geometry…, or File → Export Textured FBX…. The toolbar Export menu offers the
same three choices. The destination sheet belongs to the current document window.
Export captures the current state, including unsaved edits, without marking the
document saved or changing Undo/Redo. Source path and inode aliases are rejected.
A source change while choosing a destination cancels that export intent.

OBJ Geometry exports positions and faces. FBX Geometry exports procedural
geometry and any supplied static corner data. Textured FBX also bakes supported
procedural materials into an embedded atlas and requires complete packed UVs.
If Textured FBX reports missing packed UVs, choose FBX Geometry to export the
mesh without the baked texture. Embedded imported models, rigs, and animation
remain unsupported by these commands. The completion strip
shows the destination, byte count and original warning. Failures use the existing
error banner. Cancel/Escape prevents uncommitted publication; synchronous native
generation must finish before the workflow becomes available again. “Finishing
current export…” reports this drain honestly. A late cancellation cannot retract
an already committed output. See [ADR 0118](../../docs/adr/0118-native-obj-export-workflow.md)
and [UI verification](../../docs/obj-export-ui-verification.md) for test scope and
remaining native-panel/keyboard/accessibility acceptance.


### Stored animation authoring (#283)

In the Animations inspector, choose New Animation, give it a name and choose a
catalog type, then Create. The initial timing, discrete widget values and first
known surface commit together as one undo step. Change Type retains other stored
parameters. Parameters opens a separate captured draft for common timing, declared
dynamic controls and surface material. Apply Changes (Command-Return) commits
one transaction; Cancel or Escape discards the local draft.

Exact unsupported values stay visible and unchanged until an explicit repair.
Default removes that stored override. Slider edits use the declared discrete
projection; returning to an exactly matching original number restores its source
spelling. An invalid retained field does not block repairing a different field.
A document edit, Undo/Redo or replacement Open retires the captured draft: Cancel
and start it again. These changes participate in ordinary Undo/Redo and lossless
Save without regenerating the static mesh preview.

Type definitions load off-main and are independent of primary editing/Save. A
failed lookup retains its original cause and offers Retry; existing animation
rename/duplicate/delete remain available. This UI edits stored intent. It does not
evaluate frames, generate sound, skin a rig or resolve core #95/Apple #199.
See [ADR 0119](../../docs/adr/0119-catalog-backed-animation-authoring.md) and
[UI verification](../../docs/animation-authoring-ui-verification.md) for scoped
native evidence and unverified keyboard/focus/VoiceOver/GPU acceptance.


The same source-bound workflow now captures OBJ/FBX before opening the native
chooser; format-specific extensions, status and receipts remain attached to that
intent. FBX uses original static geometry and supplied corner normals/UV streams,
without requesting materials, textures, imported assets, rig or animation work.
The ordinary Capsule output has independent Assimp re-import evidence; this does
not establish broader export, worker isolation or M7 acceptance. See
[FBX verification](../../docs/fbx-export-verification.md) and ADR 0121.

## Additive radius input

Increase/Decrease Radius in the Canvas menu and radius controls add the same signed radius increment to each editable selected node and selected-edge endpoint, deduplicating overlaps. Bare `=` and `-` provide the same actions outside native text editing and animation focus. The step is one canvas point divided by the current canvas height, independent of fit zoom. Radius locks/read-only ownership apply, positions and explicit selection are retained, and edited radii clamp to 0.001...1. Imported values are preserved until an actual edit; clamped no-ops do not add history.

Ordinary canvas wheel changes the selected radii, or a hovered node when transient selection is empty. Command-wheel scales selected positions around their centroid without changing radii; with empty selection it still adjusts a hovered node radius. Physical Control alone follows ordinary radius behavior. Zero vertical movement, momentum-only and unsupported phase events pass through as native safeguards. Each accepted event captures its height/target and produces one undoable edit; stale document/selection/constraint contexts reject atomically.

The local AppKit canvas boundary handles pointer, marquee, hover and wheel input without a global monitor. Focus loss, Escape, disablement, window removal, plane/document replacement and resize cancel stale marquee activations. Model state remains in SwiftUI/session; view-update cancellation does not synchronously write SwiftUI state.

Add-mode ghost placement is described below. Physical keyboard, trackpad/momentum, native clipboard and VoiceOver acceptance are not established by hosted tests or rendered screenshots. No production core dependency change is required by these controls.


## Place Nodes mode

Place Nodes is a transient canvas tool, separate from immediate Add Node/New Part commands. Move the pointer to show its ghost; left press commits one placement, and each successful node becomes the next extension anchor. An eligible existing endpoint can connect and exit the tool. Otherwise placement falls back to a new node, with a nonfatal cause notice when a connection policy rejects the target. Escape or switching tools cancels preview without adding history.

Ghost radius defaults to 32 scene points, has a one-point minimum, and is retained across unanchored reentry. Radius keys and wheel change the visible ghost without editing the document. The requested preview is projected through frozen canvas scale; when conversion falls outside 0.001...1, the controls disclose the limited radius that will actually be placed. Imported anchor values are normalized only for derived preview; original archive values remain unchanged.

Extensions preserve hidden depth and follow live incident edge direction. New parts use supported document origin, otherwise 0.5, for hidden depth and attach to the selected group/component context. This native single-plane policy differs from Qt’s paired-profile width/4 seed. Geometry/plane/document replacement, undo and window lifecycle changes cancel stale placement contexts. Two-dimensional bounds stay fixed during a chain, then refit on exit.

Each placement/connection is one undo step. Preview movement/radius and cancellation create none. If cancellation arrives after a same-request graph commit, its receipt still publishes the document while the cancelled chain remains stopped. Accessible controls provide preview positioning/placement and status; hosted tests do not establish physical pointer, keyboard or VoiceOver acceptance.

## Select Whole Part

Select Whole Part selects the target part's explicit nodes and edges, including disconnected islands, so batch reverse and midpoint commands can act on the whole part. Use the part inspector, node/edge inspector or context action, or double-click a visible node/edge in Select mode. Select Part Nodes remains a separately named nodes-only convenience. Blank canvas never falls back to an arbitrary part; Add-mode press placement keeps precedence over double-click selection.

The owning component is revealed by expanding ancestors and scrolling its row into view, without replacing graph selection with component selection. This changes neither document bytes nor undo/preview state. Hidden/read-only parts remain inspectable; mutation controls still enforce their restrictions.

Targeted actions capture their rendered document context, so retained menus/views cannot select reused identities in a replacement document. A whole-part double-click arriving during a pending pure graph pick waits as one latest intent and then validates the same document; it is not queued through edits or reloads. Native physical double-click/focus and VoiceOver acceptance remain separate from hosted event and sidebar tests.


Multiple selected components expose Combine Mode and Normal Smoothing controls.
Each explicit change applies only to the selected rows in one Undo step. Invalid
smoothing drafts cannot apply; Reset Draft and Set Sharp (0°) are distinct actions.
The smoothing control is hidden when the selected rows directly link to exactly
one CutFace part. Stored cutoff values are preserved. See ADR0146.

Component management exposes Delete Component and Contents for selected subtrees
and contextual rows. It removes hidden/disabled/locked owned graph parts only when
no other component instance refers to them. One Undo restores the document; assets
and incoming references remain preserved. This intentional management operation
differs from ordinary graph editing locks. See ADR0142.

### Fine-angle canvas rotation

Canvas → Rotate Selection −1° / +1° and bare comma/period apply signed one-degree
rotation in the active Front (X/Y) or Side (Z/Y) plane. Positive angles turn
clockwise on the canvas. Text editing, animation focus, modifier chords, Add mode
and Move Origin mode keep these shortcuts from editing graph positions. Node,
edge and mixed-selection inspectors also provide labeled one-degree controls and
a locale-aware Degrees field with Apply Angle. Invalid/incomplete text disables
Apply rather than reusing an earlier numeric value. Return in the Degrees field
submits the currently displayed valid draft through the same captured command;
invalid text does not commit.

Rotation includes explicit selected nodes and selected-edge endpoints once. A
single effective pivot with a supported stored origin rotates its connected
descendants; otherwise editable participants define the centroid. Native axis
and part locks remain effective, unlike Qt's lock bypass. Controls capture the
rendered plane/document/selection/constraints and reject stale callbacks after
replacement, edits, lock changes or tool switches. Existing quarter-turn menus
are unchanged. This slice covers punctuation, menu and explicit angle controls;
Qt Shift-drag rotation and endpoint inverse kinematics remain separate work.


### Reference graph colors

Colorize Selection → Auto Color uses the visible reference image to color selected
parts. Select at least one node; explicit selected edges also contribute their
midpoints under their stored part ownership. Clear Part Colors removes overrides
for the editable selected-node parts and preserves reference/texture images. It
works without an image. All-readonly actions are disabled; mixed selections skip
read-only owners, while unresolved or ambiguous editable ownership is an atomic
error. No new keyboard shortcut is assigned.

Auto Color is available only after the current fitted reference has been prepared.
The displayed image and sampled raster share the same owned source samples and
logical fit; the original oriented source aspect determines the world rectangle,
including when rounded raster dimensions have a slightly different aspect. Both
Front and Side use the whole composed reference. Repeated RGB triples count once,
alpha and display opacity do not weight the opaque average, and outside positions
are skipped. This is encoded-source sampling, not a perceptual color-match claim.
Hiding the reference disables Auto Color as a native clarity policy; Qt checks only
for a loaded background image. Clear remains available with the image hidden.

Raster work runs off the UI actor from an immutable document snapshot, never from
a stale preview CGImage. No PNG extraction/equality is performed for UI admission.
Plane, fit, resize, pointer interaction, tool, source and lifecycle changes cancel
or invalidate pending work with monotonic epochs; changing away and back cannot
revive an old action. A precommit cancellation adds no history. A receipt already
committed to the same current document is still published after cancellation.
Each changed action is one undo transaction; no-ops retain history and preview
identities. Physical menu/keyboard/VoiceOver acceptance remains a separate check.

Weights From is shared across selected wrapping groups. Eligible bodies exclude each selected group
and its descendants, while permitting ancestors. Explicit choices apply to all supported
selected groups, including inactive and unknown wrapping modes, without changing those
modes. Mixed real references remain explicit; absent and empty references share the
Own Children display while retaining their original bytes until an actual change.
Current-source disclosure and accessible values disambiguate duplicate names with exact
IDs. See ADR0141 for validation boundaries and per-garment ownership proof requirements.

### Precision canvas input

With the canvas, a node, or the origin marker focused, bare arrows nudge by one logical canvas unit (1/H document units) in the current Front or Side plane. When Move Origin is checked, arrows move the origin instead. Brackets change selected-node spacing uniformly in three dimensions by 1±10/H, retaining radii; spacing remains available with Move Origin checked. Add mode declines both. The Nudge and Spacing disclosure and native menus expose the same actions without taking sidebar arrow navigation or text input. Accepted input captures height and context before asynchronous actor work. Existing readonly/axis locks apply. Native hosted tests cover focus and cancellation; physical input and VoiceOver remain manual checks.

The app-menu About command uses AppKit's standard panel with the packaged
icon/version, QA-aware application name and exact bundled project MIT notice.
Build Diagnostics remains a separate Help command and preserves the immutable
startup source/core capture. Standard-panel physical/VoiceOver acceptance and
full upstream attribution/help inventory remain separate.

Rig settings offers an expandable pinned template bone hierarchy with counts of
all stored edge assignments. Choosing a bone is local browsing; Assign applies
its exact name only to explicitly selected editable edges through the captured
atomic batch action. Unknown names remain manually editable. Generated skeleton
and skin display, and physical keyboard/VoiceOver acceptance remain pending.
See ADR0157 and #359.

The template browser also provides Clear Bone Assignments and Clear Bone Chain
Assignments with exact matching counts. These explicit global metadata actions
include hidden/locked parts and commit one Undo step. Selected-edge Clear All
retains its distinct editable-edge scope. Physical UI/VoiceOver remains pending.
See ADR0158 and #361.

Rig settings shows native assignment progress and separate stored/selectable
unassigned counts. Select Unassigned Edges replaces graph selection; the chosen
template bone also has Select Bone Edges, including zero-match clearing. Hovering
progress or a bone row highlights raw matches with an accent halo/dashed edge,
without history or selection changes. Exact surface/row/source ownership prevents
late exits from clearing a newer highlight; changes and stop clear stale state.
Physical pointer/keyboard/VoiceOver acceptance remains pending. See ADR0159/#363.

The isolated `MOTE3D_EXPERIMENTAL_RIG_TEMPLATE` workflow adds the complete template
solids/rings to the bone browser through the existing Metal viewport. Each surface
owns background generation and color copying, exact-name request identity and
stale/cancelled/render-error rejection. The native View menu exposes orbit, pan,
zoom and Fit; selection remains explicit text and list state. Palette resolution
follows light/dark and increased contrast. This is template visualization only;
actual generated rigs/weights/IK/deformation and physical UI/VoiceOver acceptance
remain outstanding. See ADR0160 and issue365. Production core pin is unchanged.

The experimental `MOTE3D_EXPERIMENTAL_GENERATED_RIG` local-core build adds a
read-only Generated rest preview in Rig settings. Its independent generation and
display tasks preserve the camera during weight-selection and appearance changes.
The picker includes unplaced and generated eyelid joints; choosing a highlight
does not assign document edges. Native View-menu/Fit actions provide keyboard
alternatives to dragging. Production builds retain the pinned core and do not
enable this experimental surface. Physical UI and VoiceOver acceptance remain
outstanding; the old pose controller is not used. See ADR 0163.

The generated preview also reports the selected joint's numerical weight range
and influenced body-triangle count. This copied-data calculation runs with display
preparation off the main actor; values appear only for the accepted current mesh.
Counts refer to rendered body triangles, not original vertices or skeleton solids.
Physical VoiceOver and spatial weight-inspection acceptance remain outstanding.

Generated joint hierarchy inspection preserves source indices and parent order,
including unplaced joints and derived eyelids. It shares the guarded weight
selection and leaves documents untouched. Read-only properties show model-unit
endpoints/length/radius and signed closing angles in degrees. Hierarchy preparation
is off the main actor; its original failure is shown without discarding copied
rig data. The hierarchy and properties remain available when GPU preparation
fails. This is native inspection under M5, not a claim that Qt had a separate
actual-joint numeric editor. Physical keyboard/VoiceOver acceptance is pending.

The central canvas/preview divider is resizable. Experimental generated-rest
builds provide a Model/Generated Rest selector and an Expand action in the Rig
inspector. A window owns one rest session, so moving between the inspector and
workspace preserves generation, selection and camera. Fit, Wireframe and the
View camera/Wireframe menus target the chosen workspace. Model Colors is unavailable
in rest mode; automatic orbit is unavailable in
rest mode and retains the ordinary model preference. Template clicks are explicit
selection actions; late view refreshes cannot undo a newer choice. Pointer input
checks its originating generation and presentation at invocation. Pose evaluation and physical UI/VoiceOver
acceptance remain outstanding. See ADR 0166.

Experimental generated-rest inspection also offers Model, Bones and Weights
checkboxes. Model/Bones change only the triangles drawn from the complete copied
stream, preserving camera framing and generation. Both hidden shows an explicit
status and disables camera movement. Zero-axis joints stay inspectable even when
no bones can be drawn. Weights off makes the body gray while retaining selected
bone colors, joint selection and numerical summaries; it only prepares display
colors and does not regenerate the rig. Physical rendering and VoiceOver
acceptance remain outstanding. See ADR 0167.

The experimental rest preview supports clicking a bone to select its existing
hierarchy/weight highlight. Dragging orbits the camera; a click does not assign
edges or change document history. Model surfaces block picks even though the body
is translucent; hide Model to access interior or obscured bones. Empty/body clicks
preserve selection. The hierarchy and Weight highlight picker remain the keyboard
route, including zero-axis joints with no drawable shape.

Hit testing runs on copied geometry in the background. Results from an older
source, presentation, camera or viewport projection are ignored. Picking errors
retain the rendered rest mesh and their original diagnostic. Physical pointer,
GPU, keyboard and VoiceOver acceptance remains outstanding. See ADR 0168.

Experimental builds also provide View > Preview Mode and View > Generated Rest
menu controls. Preview Mode selects Model or Generated Rest; the Generated Rest
submenu offers Show Model, Show Bones and Show Weights when that workspace is
active. They share the window's existing preferences and display preparation,
without changing documents. Old menu actions are ignored after document or
presentation replacement. The ordinary build's menus stay unchanged. Physical
menu navigation and VoiceOver acceptance remain outstanding. See ADR 0169.

Mesh previews support trackpad pinch to zoom and twist to orbit horizontally:
counterclockwise rotation follows Orbit Left, clockwise follows Orbit Right.
The gestures change the camera, never the document. Automatic rotation pauses
during gestures, honors Reduce Motion, and resumes without a catch-up jump.
Changing the source/window or hiding the preview clears incomplete input. Existing
camera menus remain available for keyboard navigation. Physical trackpad and
VoiceOver acceptance remains outstanding. See ADR 0170.

Shift-drag pans mesh previews in view points, matching the Qt interaction. Ordinary
drag still orbits. In generated-rest picking, pan intent cannot select a bone,
even if movement stays below the click threshold. Camera commands remain available
in the menu. Physical pointer/keyboard/VoiceOver acceptance remains outstanding.
See [ADR 0171](../../docs/adr/0171-preview-pointer-pan.md).

Generated-joint selections reveal their ancestors in the hierarchy. Use Reveal
Selected Joint above the hierarchy or in View > Generated Rest to reveal the same
selection again after collapsing rows. Expansion belongs to the window session;
color and weight refreshes preserve manual collapse. The hierarchy scrolls within
its own bounded area. Physical scrolling, keyboard and VoiceOver acceptance remain
outstanding; see [ADR 0172](../../docs/adr/0172-generated-joint-reveal.md).

Use Canvas > Part Visibility > Hide Other Parts in Canvas, or the part/component
inspector, to hide parts outside one resolved component subtree. Existing visibility inside the
subtree is preserved. When all outside parts are hidden, the command becomes
Show All Parts in Canvas. Show All also works without a selection and restores
parts when hierarchy metadata prevents isolation. Changes use one Undo step and
preserve locked/disabled settings and mesh inputs. Native keyboard access uses
the Canvas menu; the Qt Shift-H shortcut is not added as a global text binding.
Physical keyboard/VoiceOver acceptance remains outstanding. See
[ADR 0173](../../docs/adr/0173-canvas-part-isolation.md).

Canvas and node context menus now include Edit Graph Selection for available
midpoint, reversal, reduction and deletion commands. These act on the current
explicit selection; Select Whole Part remains targeted to the clicked node.
Unavailable context actions are omitted and Delete is marked destructive.
Secondary click or Control-click cancels Add mode without placing a node; normal
context-menu routing remains available in Select mode. Interrupting a marquee
clears its visible rectangle and hover so graph context actions can resume. Captured actions reject
replacement, selection/constraint changes and Add-mode ABA. Physical context-menu,
keyboard and VoiceOver acceptance remain outstanding. See
[ADR 0174](../../docs/adr/0174-canvas-context-actions.md).

Canvas > Part Visibility > Hide All Parts in Canvas hides every part independently
of selection or component metadata. Show All remains available for recovery,
including with a broken hierarchy. These visibility-only changes preserve locked
and disabled flags, mesh inputs and one-step Undo/Redo. The menu provides native
keyboard access; no global plain H text binding is added. Physical menu/keyboard/
VoiceOver acceptance remains outstanding. See
[ADR 0175](../../docs/adr/0175-canvas-hide-all.md).
