# ADR 0177: Current core and hollow parts

Issue: #96. Follows the dependency process in [ADR 0115](0115-reviewed-core-dependency-upgrade.md).

## Decision

Move the exact SwiftPM core revision from
`48b0ce2d6d61cf58731bb0c3e14ef5965a686d68` to
`7f02686c8e5b2951a2256a9e0a064f9c1d80da26`, the head of core `master` (core #398).
Show the hollow thickness control in the standard part inspector and remove the
`MOTE3D_EXPERIMENTAL_HOLLOW` compile flag.

The app was 122 core commits behind. Hollow geometry, Boolean repairs and Qt
texture sampling were merged in core but could not reach users. Hollow thickness
was already a lossless, undoable document command. Only the control was hidden,
because the old core ignored the value.

Hollow thickness accepts 0 to 1. Values between the endpoints cut a cavity. Both
endpoints are solid, as defined by core ADR 0201. Input uses the same engine-scalar
rules as the other part modifiers. A nonzero value too small to separate the inner
and outer walls is rejected. Qt drops values of about 0.01 and below when it saves,
and writes values within about 0.0000005 of 1 as 1. The control warns about both
and keeps the entered value.

## Unchanged boundaries

- Evaluated animation and generated rigs keep their separate opt-in flags.
- The GLB material catalog stays quarantined. The source guard passes on the new revision.
- The seven rig templates and their license are byte-identical in both core revisions.
  Their provenance now names the new revision.

## Verification

`HollowNativeHistoryTests` now runs in the ordinary suite against the pinned core.
It checks the cavity, both solid endpoints, undo and redo, save and reopen, stale
edits and invalid input. `PartHollowControlsTests` types into the mounted native
field and checks Return, Escape, an out-of-range value, undo and the resulting
preview mesh. It also renders the controls in light and dark. Hosted `make ci` is the gate for the whole suite.

Physical inspector, viewport and VoiceOver acceptance remains open in #96.
