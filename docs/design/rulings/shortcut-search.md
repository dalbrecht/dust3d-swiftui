---
id: shortcut-search
noun: Shortcut search
status: ruled
owner: system
cells:
  macos: "Search matches actions, keys and where they work, ignoring case, in the listed order."
assertions:
  - kind: unit-test
    ref: "KeyboardShortcutHelpTests.testSearchFindsActionsKeysAndFocusScopeWithoutChangingOrder"
    platform: macos
---

On @screen:support.shortcuts a person can type a key such as Command-C to learn what it does.
