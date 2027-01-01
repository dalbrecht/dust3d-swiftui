# ADR 0180: Component pictures in the sidebar

Issue: #245.

## Decision

Show a picture of each component in the Components and Parts lists, as Qt does. Groups
show their combined parts with a folder badge. Cut faces show their outline. Disabled
parts keep their picture. A component without geometry keeps its symbol.

`ComponentPictureService` asks the core for up to 256 component previews from one
generation. `ComponentPictureRenderer` draws them on the CPU, outside the main actor, with
Qt's angle and the app viewport's lighting. It uses the component's color image when the
archive has a readable one. This needs no Metal device and adds no GPU memory per picture.

The sidebar's task owns each request. A geometry or material change cancels it, a hidden
sidebar starts none, and selection or renaming draws nothing. Pictures wait for the main
preview and materials, then for another half second. Old pictures stay until new ones
arrive. They are removed if drawing fails or another document opens.

## Costs and limits

- The core generates the model a second time for the pictures. Generation is serialized
  and only stops between phases, so an edit made while pictures are drawn can wait for
  that phase. The half-second delay keeps this away from continuous edits.
- Pictures are fitted tightly to the icon. Qt leaves a wider margin.
- Transparency, roughness, metalness and surface details are not shown.
- One batch may hold 64 MiB of preview data. A larger model keeps symbols.
- Qt also uses these pictures in its breadcrumb, drag preview and cut face chooser. Those
  places keep text and symbols here.

## Verification

Tests cover visibility order, image orientation, every component of a real model, request
errors, cancellation, redraw rules and both appearances. A side-by-side check with Qt and
timing on large models remain open.
