---
id: read-only-preview
noun: Read-only preview
status: ruled
owner: split
cells:
  macos: "Opening a file to look at it never changes it, and the preview fits whatever width the system gives."
assertions:
  - kind: unit-test
    ref: "FilePreviewDocumentTests.testShouldLoadExistingFileReadOnlyAndKeepMaterialFailureCause"
    platform: macos
  - kind: unit-test
    ref: "FilePreviewLayoutTests.testPreviewFitsNarrowSystemHostsWithoutImposingItsFloatingWindowMinimum"
    platform: macos
---

macOS owns the Quick Look window around @screen:quicklook.preview. A missing texture is named, and the shape still shows.
