# ADR 0178: Rig previews and animation in every build

Issues: #144, #145, #146. Follows [ADR 0177](0177-current-core-and-hollow-parts.md).

## Decision

Turn on the rig template preview, the generated rest preview and evaluated animation
in the normal app. This includes playback, scrubbing, procedural sound, WAV export,
and animated FBX export with WAVs.

`Package.swift` now defines `MOTE3D_EXPERIMENTAL_RIG_TEMPLATE`,
`MOTE3D_EXPERIMENTAL_GENERATED_RIG` and `MOTE3D_EXPERIMENTAL_FISH_IDLE` for the SDK,
the editor and their tests. The editor links the core's animation product directly.
The core registers that product by default from revision
`0349c8e8a95af668f7749bc98d9f1fe1762ae0c3` (core ADR 0215).

The compile conditions stay in the source for now. Removing them would reindent about
30 files and hide this change. Deleting one list in `Package.swift` turns the features
off again if acceptance finds a blocking fault.

## Unchanged boundaries

- The GLB material catalog stays quarantined, and the editor still has no GLB import or export.
- Clips still require their matching template rig, and existing size and timing limits apply.
- The aborting async test recorded in #199 stays out of the suite.

## Verification

The rig, animation and Metal tests that needed experimental flags now run in the
ordinary suite, so hosted `make ci` is the gate.

Still open: comparison of motion, weights and sound with the Qt app, and physical
playback, audio, pointer and VoiceOver acceptance.
