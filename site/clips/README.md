# The app recordings on the site

Every recording is made by a script, so after the app changes you can make them all again:

```sh
pnpm clips --app path/to/Mote3D.app            # all of them, about five minutes
pnpm clips --app path/to/Mote3D.app sizes      # only the ones you name
```

Then run `pnpm test`, and look at each one in the preview. The site needs no change: it reads `src/clips/clips.json`.

**Before you start**

- Use a release build made on this Mac. From the top of the repository:
  `DUST3D_PACKAGE_CONFIGURATION=release ./script/build_and_run.sh --editor --build-only`. The driver can't load into a notarized download.
- Quit Mote3D. The recorder won't start while it is open, so it can't touch your work.
- Allow Screen Recording for the app you run the command from, in System Settings > Privacy & Security.

Mote3D opens behind your other windows and doesn't take the keyboard or pointer, so you can keep working. Leave its window alone, and don't
minimize it.

## When the app has changed

If a control was renamed or removed, the recorder stops that clip, names the control and keeps the old recording. Change the name in
`scripts/`, and record that clip again. It can't tell when a control does something new, so always look at the result.

## Files

- `clips.mjs`: the list. For each clip: the character, what is taken away from it at the start, its speed and quality, and its description.
- `scripts/<name>.txt`: what the pointer does. Lines above `=== record ===` are not recorded.
- `record.mjs`: runs everything.
- `tool/`: the driver that plays a script inside Mote3D, the recorder, the encoder, and the maker of starting documents.

To add a clip, add it to `clips.mjs`, write its script, record it, and show it with `<Clip {...clipOf('name')} />`.

## Script steps

Positions are points in a 1300 by 820 window, from the top left. Times are seconds.

| Step | What it does |
| --- | --- |
| `press 0.6 Play` | Moves to the control with that accessibility name in 0.6 seconds, and clicks it. `Node 12` is a dot. |
| `at 560 760`, `move 560 760 0.5` | Puts the pointer there, or moves it there |
| `click`, `down`, `up`, `drag 900 600 1` | Uses the mouse button |
| `map 0 0.3 0.325 Node 1` | Says that Node 1 is at 0 across and 0.3 up, with radius 0.325, as in `brand/cast/characters.py`. Needed again after the canvas refits. |
| `to 0.2 0.4 0.5`, `dot 0.2 0.4 0.5`, `pull 0.2 0.4 0.5` | Moves, clicks or drags to a place on the model, after `map` |
| `wheel 20 0.03` | Turns the wheel 20 steps, 0.03 seconds apart. Negative turns it down. On a selected dot, turn at most 30 steps and then `settle`, because Mote3D drops turns when more than 32 are waiting. |
| `scroll 300 1` | Scrolls down 300 points in a second |
| `key m`, `hold shift`, `hold` | Presses a key; holds shift; lets go |
| `menu View > Hide Sidebar` | Picks a menu item |
| `settle` | Waits until the app and its preview are done. The recording plays this part faster. |
| `wait 1` | Waits |
| `say Press M to mirror it.` | Shows this line under the recording from here on |
| `list` | Writes the names and places of all controls to the log. Use it with `--keep`, which leaves the log in place. |
| `# note` | Is skipped |
