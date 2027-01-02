# Mote3D site decisions

## 2027-01-02 · Blender sets with live characters
- Decided by: Don Albrecht
- Why: The scenery can be rich while the characters stay playable.
- Rejected: A scroll film, which visitors only watch; a fully live world, which is heavy on phones.
- Rests on: Don's choice, 2027-01-02.

## 2027-01-02 · The look is a block party
- Decided by: Don Albrecht
- Why: It is loud and fun, and gives Blender sets a job.
- Rejected: Pop-up book, join-the-dots, model kits and cutaway workshop on their own.
- Rests on: Don's steer to combine the street-fair look with the pop-up book and balls, sticks and blocks.

## 2027-01-02 · The homepage toy imitates the app and says so
- Decided by: Claude, default
- Why: Running the C++ engine in a browser is untested and would be a project of its own.
- Rejected: A WebAssembly build of the engine.

## 2027-01-02 · The dragon stands upright on the biped rig
- Decided by: Claude, default
- Why: Mote3D has no dragon rig, and the sketch Don picked shows it upright.
- Rejected: Quadruped and bird rigs.
- Rests on: The seven rig templates in Sources/Dust3DKit/RigTemplates.

## 2027-01-02 · The site goes public with the first download
- Decided by: Claude, default
- Why: Every guide needs the app, so a visitor without it cannot finish anything except the toy.
- Rejected: Launching first with a "coming soon" page; offering an unsigned DMG with the steps past macOS's block.

## 2027-01-02 · The characters are for personal learning only
- Decided by: Don Albrecht
- Why: They are the brand's mascots.
- Rejected: CC BY 4.0, CC BY-NC 4.0, MIT and CC0.
- Rests on: Don's choice, 2027-01-02. The reason is Claude's reading of it.

## 2027-01-02 · Readers build the real characters
- Decided by: Claude, default
- Why: The creature on the homepage should be the one a reader finishes.
- Rejected: Simpler tutorial versions, which need a second set of files.

## 2027-01-02 · The icon is a half-finished creature on violet
- Decided by: Don Albrecht (no pink background, more depth, a match for the Dock); Claude, default (violet, the character)
- Why: One finished eye and one made of dots shows what the app does. Violet contrasts most with the lime.
- Rejected: Pink; cream, which washed out the lime; near-black, which looked dull; blue, which the Viewer uses. The awning and the recessed room, which turned to clutter at Dock size.
- Rests on: Renders compared beside Apple's icons at Dock size.

## 2027-01-02 · The bird is a cockatoo
- Decided by: Don Albrecht
- Why: Not stated.
- Rejected: The tanager from the Tanager logo, which was built first.

## 2027-01-02 · The dragon's wings follow its chest
- Decided by: Claude, default
- Why: On the cape bones the wings sagged to the ground in both clips and jumped when the idle repeated.
- Rejected: Cape bones.
- Rests on: Both versions rendered in the idle and the dance.

## 2027-01-02 · Each body is one wrapped skin
- Decided by: Claude, default
- Why: The plain joined parts looked angular beside the icon and creased at the joints. The Wrap modifier is in the app, so readers can do the same.
- Rejected: Plain joined parts.
- Rests on: Both versions of the alien and the dragon, rendered.

## 2027-01-02 · The cast is approved
- Decided by: Don Albrecht
- Why: Approved from the turntable video.
- Rejected: None.

## 2027-01-02 · The site is built with Sagegrouse
- Decided by: Don Albrecht
- Why: Not stated.
- Rejected: Hand-written static files with no build step.

## 2027-01-02 · Sagegrouse's git hooks are not installed
- Decided by: Claude, default
- Why: Hooks are shared by every checkout of the repository, so they would also run on commits to the app.
- Rejected: `sagegrouse init`, which installs them.
- Rests on: The Sagegrouse README.

## 2027-01-02 · The o in the wordmark is the creature's eye
- Decided by: Claude, default
- Why: It ties the name to the icon and still reads as an o. Each later app can turn one letter into its own object.
- Rejected: Plain Rubik 900.

## 2027-01-02 · The street has side walls, three rows and ground in front
- Decided by: Don Albrecht asked for more depth and approved the result; the method is Claude's.
- Why: Two flat rows with a soft shadow looked like stickers.
- Rejected: The flat version.

## 2027-01-02 · The sky is blue and the cast stands on violet
- Decided by: Don Albrecht
- Why: Not stated.
- Rejected: The yellow sky from the sketch, and the cast on blue.

## 2027-01-02 · A soft glow sits behind each character on violet
- Decided by: Claude, default
- Why: The dragon's wings and ears are the same violet as the paper and partly disappeared.
- Rejected: Recoloring the approved dragon.

## 2027-01-02 · Cut-paper clouds fill the sky, the largest behind the wordmark
- Decided by: Don Albrecht
- Why: Not stated.
- Rejected: An empty sky.

## 2027-01-02 · The homepage shows each character's real dots until there are recordings
- Decided by: Claude, default
- Why: The recordings are made together with the guides. Dots read from the characters' own files show how the app works, and stay true.
- Rejected: Empty video frames, and imitation screenshots.
- Rests on: brand/cast/models/*.ds3

## 2027-01-02 · Guides are listed without links until they exist
- Decided by: Claude, default
- Why: A link to a missing page is a dead end.
- Rejected: Hiding the two tracks.

## 2027-01-02 · Without 3D, the toy is a flat drawing that still works
- Decided by: Claude, default
- Why: The dots stay draggable, which three still pictures would not allow.
- Rejected: The stills named in the first design.

## 2027-01-02 · The street is one layer behind the cast
- Decided by: Claude, default
- Why: Nothing in the set stands in front of a character, and live shadows replace the baked ones.
- Rejected: A second foreground picture.

## 2027-01-02 · The letters over the street say BUILD A CREATURE
- Decided by: Don Albrecht
- Why: Not stated.
- Rejected: CREATURE alone.

## 2027-01-02 · The site has a changelog of its own at /changelog/
- Decided by: Don Albrecht asked for a changelog; Claude, default, for its form
- Why: CHANGELOG.md has hundreds of entries written for developers. The page tells people what they can now do, and links to the full list.
- Rejected: Showing CHANGELOG.md as it is.
- Rests on: CHANGELOG.md, tanager.donalbrecht.com/changelog

## 2027-01-02 · The recordings of the app are made by scripts
- Decided by: Don Albrecht, that they must be repeatable; Claude, default, for the method
- Why: The app's interface will keep changing. One command records every clip again from the current build.
- Rejected: Recording by hand, and moving the real pointer, which would take the Mac over while it records.

## 2027-01-02 · The app's recordings start from the finished characters with pieces taken away
- Decided by: Claude, default
- Why: The colors, face and proportions match the cast on the page, and a change to a character reaches its clip.
- Rejected: Starting from an empty document, which takes too long to watch.

## 2027-01-02 · The site is hosted like Sagegrouse and Tanager
- Decided by: Don Albrecht (mirror both); Claude, default (the address, and publishing by script)
- Why: Both are Cloudflare Workers on donalbrecht.com. From Sagegrouse: the Worker and the Markdown copies. From Tanager: the publish script, the security headers and the 404 page.
- Rejected: Sagegrouse's automatic publishing on each merge. It is set up in Cloudflare's dashboard, and a script keeps going public a choice.

## 2027-01-02 · AI training on the site is declined
- Decided by: Claude, default
- Why: Sagegrouse's default says yes, but the characters are for personal learning only. Search and answers stay allowed.
- Rests on: brand/LICENSE.
