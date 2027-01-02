# Mote3D

Mote3D is a 3D modeling app for macOS, written in SwiftUI and Metal. Draw a model as connected nodes, then
texture, rig and animate it, and export it as GLB, FBX or OBJ. It opens and saves `.ds3` files.

Mote3D is its own product. It began as a fork of [Dust3D](https://github.com/huxingyi/dust3d) by Jeremy HU and
contributors, and replaces the Qt interface with a native one. The app contains no Qt. See [Credits](#credits).

## Build and run

You need macOS 14 or later and Xcode with Swift 6.

| Task | Command |
| --- | --- |
| Run Mote3D | `./script/build_and_run.sh --editor` |
| Run the read-only Mote3D Viewer | `./script/build_and_run.sh` |
| Run every check | `make ci` |
| Make a DMG for Apple Silicon and Intel | `./script/package_release.sh 0.1.0` |

The DMG goes to `dist/release`. See [ADR 0184](docs/adr/0184-downloadable-editor.md) for signing and notarizing.
For a local optimized build, set `DUST3D_PACKAGE_CONFIGURATION=release` when running `./script/build_and_run.sh`.

Read the [editor guide](Sources/Dust3DEditor/README.md) for what the app does and its command line, and
[native/README.md](native/README.md) for the architecture and coding standards. The modeling engine is in
[dust3d-core](https://github.com/dalbrecht/dust3d-core).

Repository, module and script variable names still start with `Dust3D`. They are internal. See
[ADR 0185](docs/adr/0185-mote3d-product-identity.md).

## Interface reference

Every screen, menu and sheet is documented with [UI Jig](https://uijig.com): [screens and flows](docs/flows/generated),
[components and colors](design-system) and [how each part must behave](docs/design/generated/ledger.md). See
[ADR 0189](docs/adr/0189-ui-jig-documentation.md) for how to update them.

## The original Dust3D app

This repository no longer contains the Qt app or its engine source. To build or download Dust3D, go to
[huxingyi/dust3d](https://github.com/huxingyi/dust3d). See [ADR 0186](docs/adr/0186-remove-qt-application.md).

## Rendering and the Swift modules

The viewer, editor and macOS file-preview providers render supported embedded GLB
base-color textures, vertex colors, material factors/scalars, sampler wrapping/
filtering and alpha policy. Ordinary geometry remains available on optional
material preparation failure; invalid required model data fails explicitly.
Imported atlas/baking, additional maps/features and textured exports remain open.
See [viewer](docs/imported-material-viewer-verification.md),
[editor](docs/imported-material-editor-verification.md) and
[file-preview verification](docs/imported-file-preview-verification.md).

Use **Model Colors** in the Viewer toolbar or View menu to switch between the
authored appearance and neutral shading for that window. Neutral shading uses
geometry normals and the native renderer’s existing alpha and sidedness rules,
including supported texture alpha. Qt removes the material maps and retains
vertex alpha when toggling color, so textured cutouts can look different. A
pending or failed open retains the last accepted mesh and its materials. The
toolbar, menu, and rendered appearance still need physical macOS acceptance.

The Swift `Dust3DKit` module provides `MeshLoader.loadIfPresent(data:)`: it returns
nil only for the reviewed core's successful no-geometry result. Other failures
retain their original status/diagnostic; `load(data:)` keeps its strict nonempty
contract for existing callers. The editor uses request-checked empty completion
to clear removed geometry while retaining stale output on genuine failures.

`MeshLoader.loadIndexed(data:maximumPayloadBytes:)` provides immutable, Sendable
vertices and UInt32 triangle indices with copied metadata. Its optional companion
returns nil only for successful no-geometry. The budget covers native exported
payloads, excluding generator workspace and Swift copies; zero uses 256 MiB.
See [indexed mesh verification](docs/swift-indexed-mesh-verification.md).
Both apps now upload unique vertices and UInt32 indices to Metal; expanded SDK
and viewport callers remain supported. See [renderer verification](docs/indexed-metal-verification.md).

`MeshGenerationSession` is an optional background actor for bounded core cache
reuse. `generateIndexed(data:)` returns copied optional geometry and cache stats;
`statistics()` and `reset()` inspect or clear retained state. Cache zero disables
retention, while indexed-output zero retains its 256 MiB default. Cache-only
issues remain distinct from primary errors. See [the ownership decision](docs/adr/0054-actor-owned-generation-sessions.md).
The editor uses document-scoped sessions; the viewer remains stateless. See
[session verification and limits](docs/swift-generation-session-verification.md).

`generateSourcedIndexed(data:)` optionally adds copied source identities, corner ranges
and complete weights while preserving cache reuse. Unknown/ambiguous/future kinds
are explicit; identities are strictly decoded without normalization. Corner ordinal
matches triangle-index position, not unique vertex index. Source/index/cache budgets
remain separate. The editor's metadata/picking adoption follows separately. See
[source hint contract and verification](docs/swift-source-hints-verification.md).

## Credits

Mote3D is built on Dust3D, Copyright (c) 2018 Dust3D Project, and is available under the same [MIT License](LICENSE).
[AUTHORS](AUTHORS), [CONTRIBUTORS](CONTRIBUTORS), [SUPPORTERS](SUPPORTERS) and
[ACKNOWLEDGEMENTS.html](ACKNOWLEDGEMENTS.html) list the people behind Dust3D. The app shows them in its About panel
and Help menu. The About panel also shows the licenses of the libraries in the engine. After changing the
`dust3d-core` version, update them with `python3 script/third_party_notices.py --core path/to/dust3d-core`.
Mote3D is not affiliated with the Dust3D project.

<!-- Sponsors begin --><!-- Sponsors end -->
## Native product roadmap

The native viewer is a standalone read-only app. The editor is a separate SwiftUI app sharing the pinned Qt-free engine and Metal renderer. The initial graph-editing slice is implemented; full modeling parity remains planned. See the [full editor implementation and repository restructuring plan](docs/editor-port-plan.md), including the proposed split into Apple UI and portable core repositories.


### Optional copied UV metadata SDK

`try MeshLoader.loadWithUvMetadata(data: archive)` returns immutable Sendable
indexed geometry and triangle-aligned UV/chart/gradient metadata. Supply
`MeshUvImageDescriptor` values for referenced image dimensions; pixels are not
decoded or baked. Unsupported source colors and missing image dimensions return
original diagnostics. Unknown mappings and component aliases remain explicit.
The default native metadata quota is 64 MiB (maximum 256 MiB), separate from
indexed geometry and excluding Swift copies/workspace/allocator overhead.

This API uses exact reviewed core revision
`2703a17ce4c1f8d21a30b23580b45520ef49c87b`. It does not activate textured editor
preview. Existing indexed sharing excludes UV/material seams; metadata corners
follow triangle index order rather than unique vertex order. See
[verification and limits](docs/swift-uv-metadata-verification.md) and
[ADR 0060](docs/adr/0060-copied-swift-uv-metadata.md). Build/test with `make ci`.


### Optional copied baked mesh SDK

`try await MeshBakingService().load(data: archive, images: decodedImages)` performs
CPU baking on a background actor and returns copied Sendable geometry, UVs,
tangent frames and RGBA8 maps. `MeshBakeImage` accepts decoded straight-alpha bytes
with explicit dimensions/row stride; the archive service below resolves/decodes retained assets.
`MeshBakeOptions` controls dimensions and independent native UV/bake quotas.

Expanded vertices preserve texture/material seams. Existing geometry-only indexed
sharing is not reused. All buffers belong to Swift before the native owner is
released. Task cancellation reaches a lifetime-pinned native token without actor
re-entry; inherited generation observes phase boundaries. `MeshLoader.loadBaked`
is a synchronous lower-level alternative for callers already off the main actor.

Both apps now use bounded background material previews with ordinary geometry
fallback. AO, textured export and full Qt parity still require acceptance. See
[ADR 0061](docs/adr/0061-copied-baked-mesh-sdk.md) and
[verification](docs/swift-baked-mesh-verification.md). Run `make ci` before publication.


### Retained archive color images

`try await ArchiveTextureBakingService().load(data: archive)` resolves retained
component color-image references, decodes their PNG samples and invokes the copied
baking SDK off the main actor. Archive/opaque asset bytes remain unchanged.
`ArchiveTextureLimits` bounds each encoded image, total encoded references and
total decoded RGBA inputs independently of native output quotas. Errors preserve
asset names and decoder causes. `MeshPNGDecoder.decode` is the synchronous
lower-level boundary for callers already outside the main actor.

Decoding preserves source-encoded RGB, straight alpha and scanline orientation;
it does not apply EXIF transforms or normalize color profiles. Keyed transparent
2/4/8-bit grayscale matches Qt's zeroed RGB policy. Logical quotas do
not include ImageIO/native workspace or the retained archive. Both native apps
now use this service for material previews. See [ADR 0062](docs/adr/0062-retained-color-image-decoding.md)
and [verification](docs/archive-texture-decoding-verification.md).

### Material renderer stage

The shared rendering module now contains a separate baked-material Metal encoder,
with actor-built owned resources, sRGB color/emission maps, linear normal/scalar
maps, GGX direct lighting and camera-sorted transparency. Both app viewports now adopt this encoder asynchronously, retaining ordinary
geometry while baking and on optional material failures. See [ownership and limitations](docs/adr/0064-owned-metal-material-renderer.md)
and [GPU verification](docs/metal-material-renderer-verification.md).

For isolated paired app/core development, see [local core integration](docs/local-core-integration.md).
