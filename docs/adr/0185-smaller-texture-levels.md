# ADR 0185: Smaller texture levels

Issue: #180. Engine side: `dalbrecht/dust3d-core` ADRs 0222 and 0223.

## Decision

The editor, viewer and file previews ask the engine for up to four texture levels, counting the base, for plain models and
for models with imported parts. The engine spaces the charts for those levels and returns only levels in which no texel
mixes two charts. The renderer already knew how to upload them and limits the sampler to the highest safe level. When the
engine returns the base only, filtering between levels stays off.

Two bake settings changed with it:

| Setting | Before | Now |
| --- | --- | --- |
| Atlas density, plain models | 512 | 4096 |
| Atlas density, models with imported parts | 256 | 4096 |
| Material maps, plain models | 128 | 256 |

Gradient charts have a fixed size in atlas units. At the old densities they took most of the atlas on a model with many
parts, and the parts' own charts became tiny. The original app uses 4096. Small charts also ruled the smaller levels out.
The smallest map limits how many levels fit, so the material maps grew to the size of the normal map.

Exports are unchanged. They keep the base maps only, and viewers of those files make their own levels.

## Measured

At these settings, every procedural test model got two or three extra levels. A bake took about 50 ms longer on Linux.

## Limits

Each triangle of an imported model has its own chart. In a model that also has procedural parts, more than about 70 such
triangles leave no room for spacing, and the base stays alone. A model with only imported parts uses its original
textures and is not affected.
