import {
  BackSide, BoxGeometry, DirectionalLight, FrontSide, HemisphereLight, Mesh, MeshBasicMaterial, NeutralToneMapping, PCFShadowMap,
  PMREMGenerator, Scene, WebGLRenderer,
} from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';

/** A white room with one bright window at the upper left, so that plastic has something to reflect. */
export function makeRoom(renderer) {
  const room = new Scene();
  const box = (size, position, brightness, side = FrontSide) => {
    const mesh = new Mesh(new BoxGeometry(...size), new MeshBasicMaterial({ side }));
    mesh.material.color.setScalar(brightness);
    mesh.position.set(...position);
    room.add(mesh);
  };
  box([20, 20, 20], [0, 0, 0], 0.62, BackSide);
  box([5, 6, 1], [-6, 6, 7], 7);
  box([2, 8, 1], [8, 2, 3], 1.6);
  const generator = new PMREMGenerator(renderer);
  const target = generator.fromScene(room, 0.03);
  generator.dispose();
  room.traverse((item) => {
    item.geometry?.dispose();
    item.material?.dispose();
  });
  return target;
}

/** A renderer with a clear background and soft shadows. */
export function makeRenderer() {
  const renderer = new WebGLRenderer({ alpha: true, antialias: true });
  renderer.toneMapping = NeutralToneMapping;
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = PCFShadowMap;
  return renderer;
}

/** Lights the scene like every other picture of the street. Returns the sun, and the room to dispose of later. */
export function addLight(scene, renderer, sunPosition, reach, shadowPixels = 512) {
  const room = makeRoom(renderer);
  scene.environment = room.texture;
  scene.environmentIntensity = 0.55;
  scene.add(new HemisphereLight('#fffaf0', '#c9b8a0', 0.7));
  const sun = new DirectionalLight('#fff6e6', 2.3);
  sun.position.set(...sunPosition);
  sun.castShadow = true;
  sun.shadow.mapSize.set(shadowPixels, shadowPixels);
  sun.shadow.radius = 5;
  const distance = sun.position.length();
  Object.assign(sun.shadow.camera, { left: -reach, right: reach, top: reach, bottom: -reach, near: Math.max(0.5, distance - reach * 2), far: distance + reach * 2 });
  sun.shadow.normalBias = 0.02;
  scene.add(sun);
  return { sun, room };
}

export async function loadModel(url) {
  const gltf = await new GLTFLoader().loadAsync(url);
  gltf.scene.traverse((item) => {
    if (!item.isMesh) return;
    item.castShadow = item.receiveShadow = true;
    item.frustumCulled = false;
  });
  return gltf;
}

export function disposeOf(model) {
  model.traverse((item) => {
    item.geometry?.dispose();
    item.material?.map?.dispose();
    item.material?.dispose();
  });
}
