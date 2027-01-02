const reducedMotion = matchMedia('(prefers-reduced-motion: reduce)');

class StreetCharacter extends HTMLElement {
  connectedCallback() {
    this.nearby = new IntersectionObserver(
      ([entry]) => {
        this.isVisible = entry.isIntersecting;
        if (this.isVisible) this.load();
      },
      { rootMargin: '200px' },
    );
    this.nearby.observe(this);
  }

  disconnectedCallback() {
    this.nearby.disconnect();
    this.scene?.dispose();
  }

  load() {
    this.loading ??= import('./character-scene.js')
      .then(({ createScene }) => createScene(this.querySelector('.view'), this.dataset.model))
      .then((scene) => this.start(scene))
      // The still picture stays when the browser has no WebGL or the model does not arrive.
      .catch((error) => console.warn('This character stays a picture:', error));
  }

  start(scene) {
    if (!this.isConnected) return scene.dispose();
    this.scene = scene;
    scene.isVisible = () => this.isVisible;
    const image = this.querySelector('img');
    const { canvas } = scene;
    canvas.tabIndex = 0;
    canvas.setAttribute('role', 'slider');
    canvas.setAttribute('aria-label', `Turn ${image.alt.toLowerCase()}`);
    canvas.setAttribute('aria-valuemin', '0');
    canvas.setAttribute('aria-valuemax', '359');
    this.turn(Number(this.dataset.turn));
    this.listen(canvas);
    image.before(canvas);
    image.remove();

    const group = this.querySelector('.clips');
    group.hidden = false;
    this.buttons = [...group.querySelectorAll('[data-clip]')];
    for (const button of this.buttons) {
      button.addEventListener('click', () => this.play(button.getAttribute('aria-pressed') === 'true' ? null : button.dataset.clip));
    }
    this.dotsButton = group.querySelector('[data-dots]');
    this.dotsButton?.addEventListener('click', () => this.showDots(!this.hasDots));
    canvas.addEventListener('webglcontextlost', () => {
      canvas.replaceWith(image);
      group.hidden = true;
    });
    if (this.dataset.autoplay && !reducedMotion.matches) this.play(this.dataset.autoplay);
    this.toggleAttribute('data-ready', true);
  }

  /** Plays a clip until another is chosen. null stops. */
  play(clip) {
    if (this.hasDots && clip) this.showDots(false);
    this.clip = clip;
    this.scene.play(clip);
    for (const button of this.buttons) button.setAttribute('aria-pressed', String(button.dataset.clip === clip));
  }

  showDots(isShown) {
    this.hasDots = isShown;
    if (isShown) this.play(null);
    this.scene.showDots(isShown ? JSON.parse(this.dotsButton.dataset.dots) : null);
    this.dotsButton.setAttribute('aria-pressed', String(isShown));
  }

  turn(degrees) {
    this.angle = ((degrees % 360) + 360) % 360;
    this.scene.turn(this.angle);
    this.scene.canvas.setAttribute('aria-valuenow', String(Math.round(this.angle) % 360));
    this.scene.canvas.setAttribute('aria-valuetext', `${Math.round(this.angle) % 360} degrees`);
  }

  listen(canvas) {
    let drag = null;
    canvas.addEventListener('pointerdown', (event) => {
      if (event.button !== 0) return;
      drag = { x: event.clientX, angle: this.angle, moved: false };
      canvas.setPointerCapture(event.pointerId);
    });
    canvas.addEventListener('pointermove', (event) => {
      if (!drag) return;
      const distance = event.clientX - drag.x;
      if (Math.abs(distance) > 5) drag.moved = true;
      if (drag.moved) this.turn(drag.angle + (distance / canvas.clientWidth) * 270);
    });
    canvas.addEventListener('pointerup', () => {
      if (drag && !drag.moved) this.poke();
      drag = null;
    });
    canvas.addEventListener('pointercancel', () => (drag = null));
    canvas.addEventListener('keydown', (event) => {
      const step = { ArrowLeft: -15, ArrowDown: -15, ArrowRight: 15, ArrowUp: 15, PageUp: 90, PageDown: -90 }[event.key];
      if (step) this.turn(this.angle + step);
      else if (event.key === 'Home') this.turn(0);
      else if (event.key === 'Enter' || event.key === ' ') this.poke();
      else return;
      event.preventDefault();
    });
  }

  /** Moves on to the next clip. */
  poke() {
    const clips = this.buttons.map((button) => button.dataset.clip);
    this.play(clips[(clips.indexOf(this.clip) + 1) % clips.length]);
  }
}

customElements.define('street-character', StreetCharacter);
