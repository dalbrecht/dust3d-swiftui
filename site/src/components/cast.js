import alien from '../../../brand/cast/models/alien.glb?url';
import camel from '../../../brand/cast/models/camel.glb?url';
import cockatoo from '../../../brand/cast/models/cockatoo.glb?url';
import dragon from '../../../brand/cast/models/dragon.glb?url';
import alienStill from '../../../brand/cast/stills/alien.webp?url';
import camelStill from '../../../brand/cast/stills/camel.webp?url';
import cockatooStill from '../../../brand/cast/stills/cockatoo.webp?url';
import dragonStill from '../../../brand/cast/stills/dragon.webp?url';

export const cast = {
  alien: { name: 'alien', model: alien, still: alienStill, clips: { idle: 'Idle', cheer: 'Cheer' }, turn: 24 },
  camel: { name: 'camel', model: camel, still: camelStill, clips: { idle: 'Idle', walk: 'Walk' }, turn: 48 },
  cockatoo: { name: 'cockatoo', model: cockatoo, still: cockatooStill, clips: { idle: 'Idle', fly: 'Fly' }, turn: 28 },
  dragon: { name: 'dragon', model: dragon, still: dragonStill, clips: { idle: 'Idle', dance: 'Dance' }, turn: 330 },
};
