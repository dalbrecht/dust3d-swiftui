# Sets

The street behind the cast on the homepage. `street.json` holds the camera, the light and where everyone stands. Blender and
the website both read it, so after a change, render the street again and save new pictures of the cast:

```sh
BLENDER=/Applications/Blender.app/Contents/MacOS/Blender
"$BLENDER" -b --factory-startup --python brand/sets/street_set.py -- wide brand/sets/street-wide.webp 100 64
"$BLENDER" -b --factory-startup --python brand/sets/street_set.py -- phone brand/sets/street-phone.webp 100 64
```

Then run `pnpm dev` in `site/` and open `/samples/street?save-stills`. Add a smaller percentage and sample count, such as
`45 24`, for a quick preview.
