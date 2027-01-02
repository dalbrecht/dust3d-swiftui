import {
  AnimationMixer, Box3, BoxGeometry, Group, Mesh, MeshBasicMaterial, PerspectiveCamera, PlaneGeometry, Scene, ShadowMaterial, Timer, Vector3,
} from 'three';
import { addLight, disposeOf, loadModel, makeRenderer } from './studio.js';

/** Layouts are written in Blender's directions, where Z is up and -Y is toward the viewer. */
const place = ([x, y, z]) => [x, z, -y];
const radians = Math.PI / 180;

/**
 * Stands characters in a rendered street. `layout` is one entry of the street's JSON file, `light` is where its sun is, and
 * `models` maps each character's name to its file.
 */
export async function createStage(view, layout, light, models) {
  const renderer = makeRenderer();
  const { domElement: canvas } = renderer;
  let loaded;
  try {
    loaded = await Promise.all(Object.keys(layout.cast).map(async (name) => [name, await loadModel(models[name])]));
  } catch (error) {
    renderer.dispose();
    throw error;
  }

  const scene = new Scene();
  const { room } = addLight(scene, renderer, place(light), 8, 2048);

  const addShadow = (width, depth, position, order) => {
    const plane = new Mesh(new PlaneGeometry(width, depth), new ShadowMaterial({ color: '#3a2c1c', opacity: 0.3 }));
    plane.rotation.x = -Math.PI / 2;
    plane.position.set(...place(position));
    plane.receiveShadow = true;
    plane.renderOrder = order;
    scene.add(plane);
  };
  addShadow(40, 12, [0, 0, 0.002], 1);
  // Painted blocks hide whatever is behind them and carry shadows on top.
  const addBlock = (center, width, depth, height) => {
    const block = new Mesh(new BoxGeometry(width, height, depth), new MeshBasicMaterial({ colorWrite: false }));
    block.position.set(...place([...center, height / 2]));
    block.renderOrder = 0;
    scene.add(block);
    addShadow(width, depth, [...center, height + 0.002], 1);
  };
  const { stage, drum } = layout;
  addBlock(stage.center, ...stage.size, stage.height);
  if (drum) addBlock(drum.center, drum.radius * 1.5, drum.radius * 1.5, drum.height);

  const characters = new Map();
  for (const [name, gltf] of loaded) {
    const { at, scale, turn } = layout.cast[name];
    const model = gltf.scene;
    const box = new Box3().setFromObject(model);
    const center = box.getCenter(new Vector3());
    model.position.set(-center.x, -box.min.y, -center.z);
    const stand = new Group();
    stand.add(model);
    stand.position.set(...place(at));
    stand.scale.setScalar(scale);
    stand.rotation.y = turn * radians;
    scene.add(stand);
    characters.set(name, { stand, turn, clips: gltf.animations, mixer: new AnimationMixer(model), size: box.getSize(new Vector3()), action: null });
  }

  const [pixelsWide, pixelsHigh] = layout.size;
  const ratio = pixelsWide / pixelsHigh;
  const camera = new PerspectiveCamera((2 * Math.atan(18 / layout.camera.lens / ratio)) / radians, ratio, 1, 60);
  camera.position.set(...place(layout.camera.position));
  camera.lookAt(...place(layout.camera.target));
  camera.updateMatrixWorld();

  let look = 0;
  let lookedAt = 0;
  let needsDrawing = true;
  let settleUntil = 0;
  const resize = new ResizeObserver(() => {
    const { clientWidth: width, clientHeight: height } = view;
    if (!width || !height) return;
    // Large screens get fewer pixels per point, so that the whole street stays smooth.
    renderer.setPixelRatio(Math.min(devicePixelRatio, 2, Math.sqrt(4_200_000 / (width * height))));
    renderer.setSize(width, height, false);
    needsDrawing = true;
  });
  resize.observe(view);

  const result = {
    canvas,
    isVisible: () => true,
    names: [...characters.keys()],
    /** Plays a clip until another is chosen. null stops. Returns the clip's length in seconds. */
    play(name, clipName) {
      const character = characters.get(name);
      const clip = character.clips.find((animation) => animation.name === clipName);
      const next = clip ? character.mixer.clipAction(clip) : null;
      if (next === character.action) return clip?.duration ?? 0;
      next?.reset().fadeIn(0.3).play();
      character.action?.fadeOut(0.3);
      character.action = next;
      settleUntil = performance.now() + 450;
      return clip?.duration ?? 0;
    },
    /** Turns everyone a little. -1 is left and 1 is right. */
    look(direction) {
      look = direction;
    },
    /** Where a character is in the picture, as fractions of its width and height. */
    frame(name) {
      const { stand, size } = characters.get(name);
      const half = (Math.hypot(size.x, size.z) / 2) * stand.scale.x * 0.72;
      const top = size.y * stand.scale.y;
      const spot = (x, y) => new Vector3(stand.position.x + x, stand.position.y + y, stand.position.z).project(camera);
      const [low, high] = [spot(-half, 0), spot(half, top)];
      return { left: (low.x + 1) / 2, top: (1 - high.y) / 2, width: (high.x - low.x) / 2, height: (high.y - low.y) / 2 };
    },
    /** The cast alone as a WebP picture, `width` pixels wide. */
    async picture(width) {
      renderer.setPixelRatio(1);
      renderer.setSize(width, Math.round(width / ratio), false);
      renderer.render(scene, camera);
      return new Promise((resolve) => canvas.toBlob(resolve, 'image/webp', 0.86));
    },
    dispose() {
      renderer.setAnimationLoop(null);
      resize.disconnect();
      disposeOf(scene);
      room.dispose();
      renderer.dispose();
      renderer.forceContextLoss();
    },
  };

  const timer = new Timer();
  renderer.setAnimationLoop(() => {
    timer.update();
    const elapsed = Math.min(timer.getDelta(), 0.1);
    if (!result.isVisible()) return;
    const isTurning = Math.abs(look - lookedAt) > 0.002;
    const isMoving = performance.now() < settleUntil || [...characters.values()].some(({ action }) => action);
    if (!isTurning && !isMoving && !needsDrawing) return;
    lookedAt += (look - lookedAt) * Math.min(1, elapsed * 5);
    for (const { stand, turn, mixer } of characters.values()) {
      stand.rotation.y = (turn + lookedAt * 11) * radians;
      mixer.update(elapsed);
    }
    renderer.render(scene, camera);
    needsDrawing = false;
  });
  return result;
}
