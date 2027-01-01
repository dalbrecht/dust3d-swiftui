# ADR 0182: Rigs and animation in ordinary exports

Issue: #146. Binds core ADR 0218 and ADR 0219. Replaces the content limits in ADR 0179.

## Decision

Every GLB export includes the baked textures, as in Qt. There is no separate untextured choice.

`EditorModelExportEncoder` serves the menus and the command line. A document with a rig goes to the
animation product, which writes its joints, weights and every clip. A document without one goes to
`NativeGLBExportEncoder`. A rig with no clips exports in its rest pose.

Textured FBX follows the same route, because Qt writes the rig in both formats. The FBX writer needs at
least one clip, so a rig without clips exports as a textured model and the note says so.

A clip made for another rig cannot be written. It is left out, and the export note names it. Qt refuses
the whole export instead. Unknown rig types and more than 128 clips are refused before native work.

The animation panel offers GLB beside FBX for a model with WAV files. Both formats use one service, one
publication path and the same clip rules. The FBX writer reserves its bake budgets from the output
budget, so it keeps its explicit limits. The GLB writer uses the ordinary bake defaults.

## Not included

Imported models still cannot be exported as GLB. Qt's command line has no model-with-WAV output, so none
is added.

## Verification

Tests cover material maps, clip order, left-out clips, a rig without clips, an unknown rig, a GLB with
WAV files and a wrong file signature. They also cover
textured FBX with and without clips. The core's files passed the Khronos validator for all seven
animation fixtures. Exporting from the running app, and comparing with Qt, remain open.
