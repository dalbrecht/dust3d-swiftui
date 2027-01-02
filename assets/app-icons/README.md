# App icons

Mote3D's creature has one finished eye and one that is still dots and sticks, on violet. Mote3D Viewer shows the
finished creature on blue. Each icon is one whole object on a smooth background, so it stays clear in the Dock. The
`.icns` files are app resources, not snapshot baselines. They are named after the SwiftPM products.

The icons and the artwork in `brand/` are Mote3D's identity. They are not covered by the repository's MIT license:
all rights are reserved.

`script/build_and_run.sh` copies the appropriate icon into each bundle and declares
`CFBundleIconFile` before ad-hoc signing. After verification, it refreshes the app
directory modification time so Launch Services can recognize rebuilt metadata at
the same path. Rebuild through that script to see the icon. This does not reset
services or change document associations.

Run `./script/check_app_bundle_rebuild.sh` to rebuild isolated temporary Editor and
Viewer bundles and verify current directory timestamps and strict signatures.
The canonical `make ci` gate includes this check. Both app and ZIP outputs are
isolated; the test verifies existing default archives stay byte-identical with
unchanged modification times. Local packaging can override the ZIP directory with
`DUST3D_ARCHIVE_OUTPUT_DIR`; it defaults to `dist/`.
See Apple's [application registration guidance](https://developer.apple.com/library/archive/documentation/Carbon/Conceptual/LaunchServicesConcepts/LSCConcepts/LSCConcepts.html).

To change the icons, edit `brand/icon/icon_scene.py`, then run the following. It needs Blender 5.3 or later and
macOS's `swiftc` and `iconutil`.

```sh
./brand/icon/build_icons.sh
./script/check_app_icons.sh
```

The 16 and 32 pixel images are framed closer, with heavier features. Verify the packaged bundle's icon
declaration and signed resource after rebuilding; Dock appearance remains a manual native check.
