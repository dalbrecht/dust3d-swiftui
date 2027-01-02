import {
  AnimationMixer, Box3, Color, CylinderGeometry, Group, InstancedMesh, Matrix4, Mesh, MeshStandardMaterial, PerspectiveCamera,
  PlaneGeometry, Quaternion, Scene, ShadowMaterial, SphereGeometry, Timer, Vector3,
} from 'three';
import { addLight, disposeOf, loadModel, makeRenderer } from './studio.js';

/** Balls and sticks for a model's dots: `nodes` are [x, y, z, radius, color] and `edges` are pairs of node numbers. */
function makeDots({ nodes, edges }) {
  const group = new Group();
  const balls = new InstancedMesh(new SphereGeometry(1, 20, 14), new MeshStandardMaterial({ roughness: 0.35 }), nodes.length);
  const sticks = new InstancedMesh(new CylinderGeometry(1, 1, 1, 10), new MeshStandardMaterial({ color: '#dca566', roughness: 0.6 }), edges.length);
  const spots = nodes.map(([x, y, z]) => new Vector3(x, y, z));
  const [matrix, turn, up] = [new Matrix4(), new Quaternion(), new Vector3(0, 1, 0)];
  nodes.forEach(([, , , radius, color], i) => {
    const size = 0.008 + radius * 0.26;
    balls.setMatrixAt(i, matrix.compose(spots[i], turn.identity(), new Vector3(size, size, size)));
    balls.setColorAt(i, new Color(color));
  });
  edges.forEach(([from, to], i) => {
    const line = spots[to].clone().sub(spots[from]);
    const length = line.length();
    if (length) turn.setFromUnitVectors(up, line.divideScalar(length));
    sticks.setMatrixAt(i, matrix.compose(spots[from].clone().lerp(spots[to], 0.5), turn, new Vector3(0.007, length, 0.007)));
  });
  for (const mesh of [balls, sticks]) {
    mesh.castShadow = true;
    mesh.frustumCulled = false;
    group.add(mesh);
  }
  return group;
}

/** Loads a model and draws it into a canvas that fills `view`. */
export async function createScene(view, modelURL) {
  const renderer = makeRenderer();
  const { domElement: canvas } = renderer;
  renderer.setPixelRatio(Math.min(devicePixelRatio, 2));

  let gltf;
  try {
    gltf = await loadModel(modelURL);
  } catch (error) {
    renderer.dispose();
    throw error;
  }

  const scene = new Scene();
  const { room } = addLight(scene, renderer, [-1.5, 4.4, 2.1], 1.5);

  const stand = new Group();
  const model = gltf.scene;
  stand.add(model);
  scene.add(stand);

  const box = new Box3().setFromObject(model);
  const size = box.getSize(new Vector3());
  const center = box.getCenter(new Vector3());
  model.position.set(-center.x, -box.min.y, -center.z);

  const floor = new Mesh(new PlaneGeometry(6, 6), new ShadowMaterial({ color: '#15121f', opacity: 0.24 }));
  floor.rotation.x = -Math.PI / 2;
  floor.receiveShadow = true;
  scene.add(floor);

  const camera = new PerspectiveCamera(22, 1, 0.1, 30);
  // Every side has to fit, because the character turns.
  const reach = Math.max(size.y, Math.hypot(size.x, size.z) * 0.98) * 1.2;
  const distance = reach / 2 / Math.tan((camera.fov / 2) * (Math.PI / 180)) + Math.max(size.x, size.z) / 3;
  const middle = size.y * 0.47;
  camera.position.set(0, middle + distance * 0.16, distance);
  camera.lookAt(0, middle, 0);

  const mixer = new AnimationMixer(model);
  const timer = new Timer();
  let action = null;
  let needsDrawing = true;
  let dots = null;

  const resize = new ResizeObserver(() => {
    const { clientWidth: width, clientHeight: height } = view;
    if (!width || !height) return;
    renderer.setSize(width, height, false);
    camera.aspect = width / height;
    camera.updateProjectionMatrix();
    needsDrawing = true;
  });
  resize.observe(view);

  const result = {
    canvas,
    isVisible: () => true,
    turn(degrees) {
      stand.rotation.y = (degrees * Math.PI) / 180;
      needsDrawing = true;
    },
    play(name) {
      const clip = gltf.animations.find((animation) => animation.name === name);
      const next = clip ? mixer.clipAction(clip) : null;
      next?.reset().fadeIn(0.25).play();
      action?.fadeOut(0.25);
      action = next;
      settleUntil = performance.now() + 400;
    },
    /** Shows a model's dots inside its faded body. null shows the body alone. */
    showDots(data) {
      if (dots) {
        disposeOf(dots);
        model.remove(dots);
      }
      dots = data ? makeDots(data) : null;
      model.traverse((item) => {
        if (!item.isMesh) return;
        Object.assign(item.material, { transparent: Boolean(data), opacity: data ? 0.2 : 1, depthWrite: !data, needsUpdate: true });
        item.castShadow = !data;
      });
      if (dots) {
        mixer.stopAllAction();
        action = null;
        model.add(dots);
      }
      needsDrawing = true;
    },
    /** The current view as a WebP picture. */
    async picture(pixels) {
      renderer.setPixelRatio(1);
      renderer.setSize(pixels, pixels, false);
      renderer.render(scene, camera);
      return new Promise((resolve) => canvas.toBlob(resolve, 'image/webp', 0.9));
    },
    dispose() {
      renderer.setAnimationLoop(null);
      resize.disconnect();
      disposeOf(model);
      room.dispose();
      renderer.dispose();
      renderer.forceContextLoss();
    },
  };

  let settleUntil = 0;
  renderer.setAnimationLoop(() => {
    timer.update();
    const elapsed = Math.min(timer.getDelta(), 0.1);
    if (!result.isVisible()) return;
    const isMoving = action || performance.now() < settleUntil;
    if (!isMoving && !needsDrawing) return;
    mixer.update(elapsed);
    renderer.render(scene, camera);
    needsDrawing = false;
  });
  return result;
}
