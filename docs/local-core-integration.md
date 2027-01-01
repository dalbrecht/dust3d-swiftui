# Isolated local core integration

For paired local development, run an isolated SwiftPM build against a checked-out `dust3d-core`:

```sh
python3 script/local_core_integration.py --core /absolute/path/to/dust3d-core \
  --build-root /absolute/path/to/disposable-builds build --product Dust3DEditor
```

Use `test --filter TestName` to run a focused test. Supported forwarded arguments are `--product`, `--filter`, `--configuration`, `--enable-code-coverage`, `--parallel`, and `--disable-swift-testing`; path, cache, linker and other overrides are rejected. Each invocation prints its own fresh build directory. Ordinary test invocations remove their directory on success or failure, including when SwiftPM fails during the build phase of the test. Interrupted commands can leave SwiftPM workers running, so their directories are retained. Remove an interrupted run’s directory after its workers have stopped. Pass `--keep-work` before `test` to retain the directory for debugging.

Standalone `build` invocations retain their directories whether they succeed or fail. Tests with `--enable-code-coverage` retain their directories for coverage collection. Artifacts are in the retained directory’s `build` subdirectory. Remove the invocation directory after collecting the artifacts you need.

The tool copies tracked and unignored app inputs into that directory, resolves the unchanged pinned manifest, then asks SwiftPM to edit the dependency to the specified core checkout. It verifies SwiftPM's workspace state and package link, protects the exact resolved file bytes, runs the GLB quarantine check, and checks both original trees, copied inputs and identity file for changes. Indexed Git submodules are represented by empty directories; their recorded identities are checked and their contents are not compilation inputs. Tracked or unignored input symlinks in either checkout, including symlinked parent directories, are rejected; their targets cannot otherwise be represented reliably in the captured source identity. The core checkout must also contain no Git-ignored files, because SwiftPM can compile them without recording them in the source digest. Use a dedicated clean core worktree and keep build products and caches outside it. All SwiftPM and compiler caches are isolated. Builds embed the actual app and core revisions, source digests and dirty states; diagnostics expose the additional core fields. A successful build is invalid if any verification fails.

This workflow does not replace the ordinary pinned `make ci` gate or reviewed core and dependency updates. It does not update the production manifest or pin. It requires SwiftPM to resolve the production dependency before switching to the local checkout, so resolution may require network access.

## Experimental animation module

Use a Core checkout exposing `Dust3DExperimentalAnimation` to build the evaluated
animation path. The helper selects that checkout before enabling its SwiftPM
product, and records both compiler flags in the build identity.

```sh
python3 script/local_core_integration.py --core /absolute/path/to/dust3d-core \
  --build-root /absolute/path/to/disposable-builds \
  test --configuration release --disable-swift-testing --filter 'NativeAnimationBridgeTests|SuppliedAnimationPreviewTests' \
  -Xswiftc -DMOTE3D_EXPERIMENTAL_GENERATED_RIG \
  -Xswiftc -DMOTE3D_EXPERIMENTAL_FISH_IDLE
```

Use `--disable-swift-testing` for XCTest-only validation: this avoids loading the
Editor app entry point during Swift Testing discovery on Xcode 27.

The native bridge contract generates a small authored Fish body, loads its Idle
and Swim clips with PCM, copies the owned poses, and skins a sampled frame through
the Editor's playback controller.
