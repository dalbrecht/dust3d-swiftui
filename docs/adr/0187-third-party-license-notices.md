# ADR 0187: Show third-party licenses in the About panel

## Context

The app contains the engine from `dust3d-core`, which compiles in Eigen, AutoRemesher, Isotropic Remesher, Earcut,
RapidXML, JSON for Modern C++ and a triangle overlap test. Some engine and library files also carry a separate notice
inside the source. Most of these licenses require their text to accompany the app. The About panel showed only the
Dust3D license.

## Decision

`script/third_party_notices.py` reads the notices from the `dust3d-core` checkout and writes
`ApplicationThirdPartyNotices.txt`. The About panel of both apps shows that file after the credits.

`make ci` compares the file with the checkout that was built. It fails when a license text changes, a source notice
moves, or `third_party` gains a library or license file without a notice.

## Consequences

- A `dust3d-core` update that changes a license needs the script run again. A new library also needs an entry in it.
- The check does not find a new notice inside a source file that has no license file. Read the source of new engine code
  that comes from elsewhere. The current list comes from the headers that the compiled sources include.
- Eigen's license requires telling people where its source is. The notices link to `dust3d-core`, and Build Diagnostics
  shows the exact revision, so `dust3d-core` must stay public.
- The triangle overlap test names no copyright holder or license in its source. The notices use the MIT License of the
  journal archive that published it. See dust3d-core issue 100 for how that source was traced.
- This list is an engineering inventory, not legal advice.
