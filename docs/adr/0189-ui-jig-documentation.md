# ADR 0189: Document the app in UI Jig

## Decision

The interface of Mote3D, the viewer and the Quick Look preview is documented with the three
[UI Jig](https://uijig.com) tools. Each one keeps plain files in this repository.

| Tool | Holds | Files |
| --- | --- | --- |
| Airframe | Colors, sizes, text styles and the components that use them | `airframe.yaml`, `design-system/` |
| Starboard | Every screen, its wireframe and the steps people take | `starboard.yaml`, `docs/flows/` |
| Gantry | How each component and key behavior must work, and the test that checks it | `gantry.yaml`, `docs/design/` |

The records describe the app as it is. The app does not read them, and nothing here changes what it builds or links.

Start with `docs/flows/generated/` for the screens and `docs/design/generated/ledger.md` for the rulings.

## Updating

After a change to the interface, edit the matching file, then run:

```bash
airframe fmt && airframe build && airframe lint --strict
```

```bash
starboard fmt && starboard generate && starboard lint
```

```bash
gantry fmt && gantry generate && gantry lint
```

These records were made with Airframe 0.30.0, Starboard 0.17.1 and Gantry 0.21.1. Never edit a `generated` folder by hand.

## Alternatives

- **Markdown pages only.** Nothing would report a new view that no page covers, or a ruling whose test was renamed.
- **A Figma file.** It would sit outside the repository and drift from the code.
- **Generated Swift tokens.** The app uses macOS system colors and text styles, which follow the user's settings. Fixed
  values would lose that, so Airframe writes JSON only.

## Limits

- The wireframes were written from the source code. They show which controls exist and their order, not exact sizes.
  Scrolling panes are drawn at full height.
- System colors are recorded at their nominal values. macOS changes them with the accent color, contrast and wallpaper.
- Gantry checks that each named test exists. `make ci` runs the tests.
- Gantry lists the buttons that no ruling covers yet. Most are Cancel buttons.
- Starboard gives one warning: in the sidebar, only a drag opens the group move confirmation. Move to Parent in the
  component inspector does the same job without a drag.
- Starboard's `state-unreachable` rule is off. Errors and finished exports are states the app enters by itself.
- CI does not run these tools.
