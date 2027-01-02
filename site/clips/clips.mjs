// The clips on the site. Each has a script in scripts/ and a starting document made from a finished character.
// speed plays the whole clip faster, and skip plays the waits that much faster again. kbps sets the quality. poster is the second shown before it plays (-1 for the end).
// crop keeps part of the window: x, y, width and height in points. Without it, only the title bar is cut.
const small = { speed: 1.15, skip: 3, kbps: 550, width: 1200, poster: -1 };

export const clips = {
  alien: {
    document: 'alien', speed: 1.25, skip: 5, kbps: 900, width: 1600, poster: -1,
    start: { keep: { body: [2, 3], 'eye stalk': [0], arm: [0], leg: [0] }, hide: ['cutface0', 'cutface1', 'pupil', 'glint', 'smile'] },
    about: 'One dot in Mote3D grows into the green alien, as dots are added for its body, eye stalks, arms and legs.',
  },
  sizes: {
    document: 'camel', ...small,
    start: {
      hide: ['cutface0', 'cutface1', 'ear', 'eye', 'pupil', 'glint', 'eyelid', 'nostril', 'smile', 'topknot', 'tail tuft', 'front hoof', 'back hoof'],
    },
    about: 'Dots in the camel’s two humps get bigger and smaller, and the humps follow.',
  },
  mirroring: {
    document: 'cockatoo', ...small,
    start: {
      hide: ['cutface0', 'cutface1', 'eye ring', 'pupil', 'glint', 'cheek', 'beak', 'lower beak', 'tail', 'tail underside',
        ...[1, 2, 3, 4, 5].map((n) => `crest feather ${n}`),
        ...[0, 1, 2].flatMap((n) => [`wing_${n}`, `wing_${n}~mirror`]),
        ...[0, 1].flatMap((n) => [`wing feathers_${n}`, `wing feathers_${n}~mirror`])],
      set: { thigh: { xMirrored: 'false' }, foot: { xMirrored: 'false' } },
    },
    about: 'The cockatoo stands on one leg. Mirroring is turned on, and the other leg appears.',
  },
  parts: {
    document: 'dragon', ...small,
    start: {
      hide: ['cutface0', 'cutface1', 'eye', 'pupil', 'glint', 'nostril', 'smile', 'belly', 'spine 1', 'spine 2', 'spine 3', 'spine 4', 'arm', 'leg', 'tail', 'snout',
        ...[0, 1, 2, 3].flatMap((n) => [`wing_${n}`, `wing_${n}~mirror`])],
    },
    about: 'The dragon’s horns, ears and tail heart come off one at a time, and then go back on.',
  },
  animation: {
    document: 'alien', ...small, crop: [450, 52, 850, 731],
    start: { hide: ['cutface0', 'cutface1'] },
    about: 'The cheer animation is picked from a list and played, and the alien throws its arms up.',
  },
};
