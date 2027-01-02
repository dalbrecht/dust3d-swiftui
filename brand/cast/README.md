# The Mote3D cast

Four characters: an alien, a camel, a cockatoo and a dragon. `models/` has an editable `.ds3` and a web-ready `.glb` of each.
See [the terms](../LICENSE) before you use them.

To change a character, edit `characters.py`, then build, test and look:

```sh
export DUST3D_BIN=path/to/Mote3D.app/Contents/MacOS/Mote3D
PYTHON=/Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13
BLENDER=/Applications/Blender.app/Contents/MacOS/Blender
"$PYTHON" brand/cast/build_cast.py /tmp/cast
"$PYTHON" -m unittest brand/cast/test_cast.py
"$BLENDER" -b --factory-startup --python brand/cast/preview_cast.py -- "$PWD/brand/cast/models/alien.glb" /tmp/alien.png
"$BLENDER" -b --factory-startup --python brand/cast/turntable.py -- brand/cast/models /tmp/cast.mp4
```

The `.glb` has shared vertices, smaller number types and 1024-pixel textures. The `.ds3` is untouched, so an export from
the app is larger and, on the alien, cockatoo and dragon, bends a little more sharply at the joints.
