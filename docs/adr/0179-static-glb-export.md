# ADR 0179: Static GLB export in the editor

ADR 0182 replaces the untextured, unrigged limits below.

Issues: #63 (core), #146. Binds core ADR 0214.

## Decision

Add GLB to the export menu, the File menu and the command line. All three use the
existing captured-document, save-panel and atomic-publication path, so GLB follows the
same source-alias, cancellation and replacement rules as OBJ and FBX.

`NativeGLBExportEncoder` copies the core's bytes and warning, then releases the native
owner. Cancelling the task signals the core's cancellation token.

The core writes untextured procedural models only. Documents with textures, surface
effects, metallic, roughness or emissive values, rigs or imported models are rejected
with the core's reason. The app shows that reason and leaves an existing file untouched.
It never exports a model with content silently missing.

Command-line `.glb` destinations previously always failed. They now export, and a
rejected document still returns exit status 1 while later outputs continue.

## Not included

Qt exports textured, rigged and animated GLB, and GLB with WAVs. Those need core work and
remain open in #146. The quarantined GLB material catalog is not used.

## Verification

Tests cover admission, limits, cancellation, format routing, the command line, a real
Capsule export, and rejection of a material-channel and an imported-model document.
Opening the result in other software and using the menus by hand remain open.
