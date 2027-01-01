# ADR 0181: Import a GLB file into a part

Issue: #143.

## Decision

The part role section has an Import GLB File button. It embeds the file as
`models/<uuid>.glb`, sets the part's role to ImportedModel and points `importedModelId`
at the asset, as Qt does. The model then follows the part's nodes. A part that changes
role also leaves boolean combination, as in Qt. All of this is one undo step.

Qt sets the role first and lets the user pick a file later. The engine rejects a part with
that role and no model, which would stop the whole preview. Here the role and file change
together, so the role menu does not offer Imported model as a separate choice.

`PartModelService` reads the file away from the main actor. It places the model on a plain
two-node part and runs the same engine and image checks as the preview. A file that fails
leaves the document unchanged and shows the engine's reason. Other edits, a new selection
or Cancel drop a pending import.

## Limits

- Files may be at most 32 MiB. Undo keeps whole documents within 64 MiB, so a large model
  leaves few undo steps.
- The engine draws moved, nested and repeated objects as the file places them (core ADR 0216).
- A model uses one material. Further materials, extra texture maps, rigs, animation and morph
  shapes are left out, and the preview names them (core ADR 0217). Qt leaves them out silently.
- Required extensions, such as Draco compression, are still refused.
- Replacing a model keeps the earlier one in the archive, as with color images.

## Verification

Tests cover exact undo and redo, replacement, invalid identities and files, a real model
drawn through the engine, a rigged scene with two objects, cancellation and edits made during an import. Use of the file
chooser by hand and a comparison with Qt remain open.
