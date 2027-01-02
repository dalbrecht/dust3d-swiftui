# The Mote3D site

Built with [Sagegrouse](https://github.com/dalbrecht/sagegrouse) and Astro. Needs Node 24 and pnpm.

```sh
pnpm install --ignore-scripts
pnpm dev             # preview; the shared parts are at /samples/street
pnpm test
pnpm build           # writes dist/
```

- `src/street/`: the parts that are not about Mote3D. They name no app.
- `src/components/`: Mote3D's own parts. Models, stills and the wordmark come from `../brand/`.
- `clips/`: makes the recordings of the app. `pnpm clips --app path/to/Mote3D.app` records them all again; see [its notes](clips/README.md).
- `src/clips/`: the recordings. Don't edit these by hand.
- `content/guide/`: guides in progress, one folder per stage. `pnpm exec sagegrouse new guide my-guide` starts one.
- `src/content/releases/`: the notes on `/changelog/`, one folder per version, written for people who use the app. At a release, rename
  `first-version`, title it `Version 1.0` and add a `date`.
- `decisions.md`: what was decided, by whom and why.

After a character changes, open `/samples/street?save-stills` in the preview to save new stills from the live viewer.
