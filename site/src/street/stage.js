const reducedMotion = matchMedia('(prefers-reduced-motion: reduce)');

/** Swaps the cast's picture for live characters once the page has loaded. */
class StreetStage extends HTMLElement {
  connectedCallback() {
    this.data = JSON.parse(this.dataset.stage);
    this.still = this.querySelector('.cast-still');
    this.isPhone = matchMedia(this.data.phoneQuery);
    this.nearby = new IntersectionObserver(([entry]) => (this.isVisible = entry.isIntersecting));
    this.nearby.observe(this);
    this.listeners = new AbortController();
    const { signal } = this.listeners;
    this.isPhone.addEventListener('change', () => this.load(), { signal });
    addEventListener('pointermove', ({ clientX, pointerType }) => {
      if (pointerType === 'mouse' && !reducedMotion.matches) this.scene?.look((clientX / innerWidth) * 2 - 1);
    }, { signal });
    const begin = () => (window.requestIdleCallback ?? setTimeout)(() => this.load());
    if (document.readyState === 'complete') begin();
    else addEventListener('load', begin, { once: true, signal });
  }

  disconnectedCallback() {
    this.nearby.disconnect();
    this.listeners.abort();
    this.clear();
  }

  clear() {
    const { scene } = this;
    this.scene = null;
    this.still.hidden = false;
    for (const button of this.querySelectorAll('.poke')) button.remove();
    scene?.canvas.remove();
    scene?.dispose();
  }

  async load() {
    this.clear();
    const layout = this.isPhone.matches ? 'phone' : 'wide';
    this.layout = layout;
    try {
      const { createStage } = await import('./stage-scene.js');
      const scene = await createStage(this, this.data.layouts[layout], this.data.light, this.data.models);
      // The window may have changed shape while the models were loading.
      if (!this.isConnected || this.layout !== layout || this.scene) return scene.dispose();
      this.start(scene);
    } catch (error) {
      // The picture stays when the browser has no WebGL or a model does not arrive.
      console.warn('The street stays a picture:', error);
    }
  }

  start(scene) {
    this.scene = scene;
    scene.isVisible = () => this.isVisible;
    scene.canvas.setAttribute('aria-hidden', 'true');
    scene.canvas.addEventListener('webglcontextlost', () => this.scene === scene && this.clear());
    this.still.after(scene.canvas);
    this.still.hidden = true;
    for (const name of scene.names) {
      if (!reducedMotion.matches) scene.play(name, this.data.idle);
      const button = document.createElement('button');
      const frame = scene.frame(name);
      button.type = 'button';
      button.className = 'poke';
      button.setAttribute('aria-label', this.data.pokes[name].label);
      for (const side of ['left', 'top', 'width', 'height']) button.style[side] = `${frame[side] * 100}%`;
      button.addEventListener('click', () => this.poke(name));
      this.append(button);
    }
  }

  /** Plays a character's own clip for a few seconds. */
  poke(name) {
    const { scene } = this;
    const seconds = scene.play(name, this.data.pokes[name].clip);
    this.rests ??= {};
    clearTimeout(this.rests[name]);
    const rounds = Math.max(1, Math.round(4 / seconds));
    this.rests[name] = setTimeout(() => {
      if (this.scene === scene) scene.play(name, reducedMotion.matches ? null : this.data.idle);
    }, seconds * rounds * 1000);
  }
}

customElements.define('street-stage', StreetStage);
