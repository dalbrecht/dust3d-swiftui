# ADR 0183: Textured export of imported models

Issue: #146. Binds core ADR 0220 and ADR 0221.

## Decision

GLB and textured FBX exports of a document with embedded models use the core's source-aware export. The app
decodes the model and component images as the preview does. Other documents keep the ordinary route.

Files saved by Qt hold each imported texture twice: inside the model, and as the component's color image. Export
therefore allows 256 MiB of decoded images instead of the preview's 64 MiB, and the same for texture sampling.

The component's image replaces the model's color, as in Qt. Before core ADR 0220, such a file could not be baked at all. A preview with only imported
models now also uses the bake when a component image is assigned, so it shows that image.

A document with an imported model and a rig exports both through the animation product. An imported model follows the
bones of the nearest procedural surface, as in the animated preview. Combined export uses the same path.

## Not included

A skeleton or animation inside an imported GLB file is still left out, and the preview names it.

## Verification

Tests export the imported fixture as GLB and textured FBX and check its material settings and embedded color map.
Exporting from the running app, and comparing with Qt, remain open.
