# ADR 0186: Remove the Qt application

## Context

Mote3D is an alternative fork of Dust3D without Qt (ADR 0185). This repository still held the Qt app. Its workflow built
that app for Linux, Windows and macOS after every merge. No Mote3D target compiled or read any of it: the engine comes
from the pinned `dust3d-core` package.

## Decision

Remove these from this repository:

- `application`, the Qt interface, and its bundled libraries.
- `dust3d` and `third_party`, the older copy of the engine and its libraries.
- `ci`, which packaged, tested and formatted that source.
- The `release`, `debug` and `development` workflows, which built or formatted only that source.

`dust3d-core` keeps its copy of the Qt app as a reference, because some of its tests read files there.

## Consequences

- Paths such as `application/sources` in older documents refer to `dust3d-core` or to this repository's history.
- Comparing exports with the original app needs a build from `dust3d-core` or the original project.
- The agent modeling scripts no longer look for a Qt build in this repository. They use `DUST3D_BIN` or an installed app.
- Merging changes from the original project here will conflict in the removed folders. Take engine changes through
  `dust3d-core`.
- No workflow here makes Linux or Windows downloads. Mote3D runs on macOS only.
