---
id: draft-field
noun: Draft field
status: ruled
owner: split
cells:
  macos: "Typing edits a draft; Apply or Return saves it, Reset brings back the stored value even from empty or invalid text."
assertions:
  - kind: unit-test
    ref: "InspectorResetTests.testResetRestoresEmptyAndInvalidNativeNumericText"
    platform: macos
---

AppKit owns the text field. Mote3D owns the draft: a @component:draft-field never writes to the document while text is being typed or reset.
