# ADR 0185: Mote3D product identity

## Context

The app called itself "Dust3D Editor" and used `org.dust3d` identifiers, which belong to the original project. Mote3D is
an independent product: an alternative fork of Dust3D without Qt.

## Decision

| Item | Before | Now |
| --- | --- | --- |
| App | Dust3D Editor, `Dust3DEditor.app` | Mote3D, `Mote3D.app` |
| Viewer | Dust3D Viewer, `Dust3DViewer.app` | Mote3D Viewer, `Mote3DViewer.app` |
| App identifier | `org.dust3d.editor` | `com.dalbrecht.mote3d` |
| Viewer identifier | `org.dust3d.viewer` | `com.dalbrecht.mote3d.viewer` |
| Node clipboard type | `org.dust3d.node-clipboard.v1` | `com.dalbrecht.mote3d.node-clipboard.v1` |
| Download | `Dust3D-Editor-VERSION.dmg` | `Mote3D-VERSION.dmg` |

Extension identifiers, log subsystems and recovery notifications follow the app identifier. Text in the app that said
"Qt" now says "Dust3D" where it describes the original app.

These stay as they were:

- The `.ds3` format and its type identifier, `org.dust3d.document`. Dust3D defines the format, and Mote3D imports the type.
- The license, authors, contributors, supporters and acknowledgements. The About panel says that Mote3D began as a fork.
- Repository, SwiftPM product, module and `DUST3D_` variable names. They are internal.
- Names written inside exported files, such as the FBX creator and texture names. They come from the core, and other
  tools may depend on them.

## Consequences

macOS treats the app as new. Window positions and recent files start fresh. The app stores no other preferences.
Recovery copies from earlier builds stay in `~/Library/Application Support/org.dust3d.editor/RecoveryCopies`. The app
never read them back, so nothing is moved. Nodes copied in an earlier build can't be pasted as rich node data.

No version has been released under the old identifiers. Changing them after a release would need a migration.

Earlier ADRs and verification notes keep the names that were in use when they were written.
