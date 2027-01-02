---
id: about-credits
noun: About credits
status: ruled
owner: split
cells:
  macos: "The standard About panel, with a visible note for any credits file that is missing."
assertions:
  - kind: unit-test
    ref: "ApplicationAboutPanelTests.testMissingAttributionResourcesRemainVisible"
    platform: macos
---

AppKit owns the panel at @screen:support.about. Mote3D supplies the credits of the original Dust3D project and never drops them silently.
