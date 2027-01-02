import { copyOf, eyesOf, flatBody, HALF, joinedTo, LIMITS, moveDot, project, resizeDot, SHAPES } from './dots.js';
import { createBody } from './toy-body.js';

const reducedMotion = matchMedia('(prefers-reduced-motion: reduce)');
const KEYS = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, 1], ArrowDown: [0, -1] };

class DotToy extends HTMLElement {
  connectedCallback() {
    this.page = this.querySelector('.page');
    this.canvas = this.querySelector('canvas');
    this.flat = this.querySelector('.flat');
    this.sticks = this.querySelector('.sticks');
    this.balls = [...this.querySelectorAll('.dot')];
    this.slider = this.querySelector('input[type=range]');
    this.news = this.querySelector('[role=status]');
    this.view = this.angle = 0;
    this.chosen = null;

    this.draw3D = createBody(this.canvas);
    this.canvas.addEventListener('webglcontextlost', () => {
      this.draw3D = null;
      this.redraw();
    });
    this.resize = new ResizeObserver(() => this.redraw());
    this.resize.observe(this.page);

    this.balls.forEach((ball, i) => this.listen(ball, i));
    this.page.addEventListener('click', (event) => this.tapPage(event));
    this.slider.addEventListener('input', () => {
      resizeDot(this.dots[this.chosen ?? 0], Number(this.slider.value));
      this.redraw();
    });
    for (const button of this.querySelectorAll('[data-shape]')) button.addEventListener('click', () => this.begin(button.dataset.shape));
    for (const button of this.querySelectorAll('[data-view]')) button.addEventListener('click', () => this.turnTo(Number(button.dataset.view)));
    this.querySelector('[data-again]').addEventListener('click', () => this.begin(this.shape));
    for (const control of this.querySelectorAll('[disabled]')) control.disabled = false;
    this.begin('alien', false);
  }

  disconnectedCallback() {
    this.resize.disconnect();
    cancelAnimationFrame(this.frame);
    cancelAnimationFrame(this.turning);
  }

  begin(shape, isNews = true) {
    this.shape = shape;
    this.drag = null;
    this.dots = copyOf(shape);
    this.choose(null);
    for (const button of this.querySelectorAll('[data-shape]')) button.setAttribute('aria-pressed', String(button.dataset.shape === shape));
    this.redraw();
    if (isNews) this.news.textContent = `${SHAPES[shape].label}, from the start.`;
  }

  /** Marks a dot as the one that the slider and a tap on the page will change. */
  choose(number) {
    this.chosen = number;
    const near = number === null ? [] : joinedTo(SHAPES[this.shape].edges, number);
    this.balls.forEach((ball, i) => {
      ball.classList.toggle('is-chosen', i === number);
      ball.classList.toggle('is-near', near.includes(i));
    });
    this.querySelector('.size-of').textContent = this.dots[number ?? 0].name;
    this.slider.value = this.dots[number ?? 0].r;
  }

  turnTo(view) {
    this.view = view;
    this.drag = null;
    for (const button of this.querySelectorAll('[data-view]')) button.setAttribute('aria-pressed', String(Number(button.dataset.view) === view));
    this.news.textContent = view ? 'From the side. Left is the front.' : 'From the front.';
    cancelAnimationFrame(this.turning);
    const [start, began] = [this.angle, performance.now()];
    const step = (now) => {
      const part = reducedMotion.matches ? 1 : Math.min(1, Math.max(0, now - began) / 650);
      this.angle = start + (view - start) * (1 - (1 - part) ** 4);
      this.redraw();
      if (part < 1) this.turning = requestAnimationFrame(step);
    };
    this.turning = requestAnimationFrame(step);
  }

  /** The dots' units in one pixel of the page. */
  get unit() {
    return (2 * HALF) / this.page.clientHeight;
  }

  listen(ball, i) {
    ball.addEventListener('pointerdown', (event) => {
      if (event.button !== 0) return;
      this.choose(i);
      this.drag = { i, x: event.clientX, y: event.clientY };
      ball.setPointerCapture(event.pointerId);
    });
    ball.addEventListener('pointermove', (event) => {
      if (this.drag?.i !== i) return;
      moveDot(this.dots[i], (event.clientX - this.drag.x) * this.unit, (this.drag.y - event.clientY) * this.unit, this.view);
      Object.assign(this.drag, { x: event.clientX, y: event.clientY });
      this.redraw();
    });
    for (const type of ['pointerup', 'pointercancel']) ball.addEventListener(type, () => (this.drag = null));
    ball.addEventListener('focus', () => this.choose(i));
    ball.addEventListener('keydown', (event) => {
      if (event.metaKey || event.ctrlKey || event.altKey) return;
      const dot = this.dots[i];
      const step = event.shiftKey ? 0.2 : 0.05;
      if (KEYS[event.key]) moveDot(dot, KEYS[event.key][0] * step, KEYS[event.key][1] * step, this.view);
      else if (event.key === '+' || event.key === '=') resizeDot(dot, dot.r + 0.02);
      else if (event.key === '-' || event.key === '_') resizeDot(dot, dot.r - 0.02);
      else return;
      event.preventDefault();
      this.choose(i);
      this.redraw();
      this.tell(dot);
    });
  }

  /** With a dot chosen, a tap on an empty place moves it there. */
  tapPage(event) {
    if (event.target.closest('.dot') || this.chosen === null) return;
    const box = this.page.getBoundingClientRect();
    const dot = this.dots[this.chosen];
    const [x, y] = project(dot.at, this.view);
    const [right, up] = [(event.clientX - box.left - box.width / 2) * this.unit, (box.top + box.height / 2 - event.clientY) * this.unit];
    moveDot(dot, right - x, up - y, this.view);
    this.redraw();
    this.tell(dot);
  }

  /** Says where a dot is, once its movement has stopped. */
  tell(dot) {
    clearTimeout(this.telling);
    this.telling = setTimeout(() => {
      const [right, up] = project(dot.at, this.view).map((value) => Math.round(value * 100));
      this.news.textContent = `${dot.name}: ${Math.abs(right)} ${right < 0 ? 'left' : 'right'}, ${Math.abs(up)} ${up < 0 ? 'down' : 'up'}, size ${Math.round(dot.r * 100)}`;
    }, 350);
  }

  redraw() {
    cancelAnimationFrame(this.frame);
    this.frame = requestAnimationFrame(() => this.draw());
  }

  draw() {
    const { clientWidth: width, clientHeight: height } = this.page;
    if (!width || !height) return;
    const { edges } = SHAPES[this.shape];
    const wide = (HALF * width) / height;
    this.flat.toggleAttribute('hidden', Boolean(this.draw3D));
    this.canvas.hidden = !this.draw3D;
    if (this.draw3D) this.draw3D({ dots: this.dots, edges, eyes: eyesOf(this.shape, this.dots), view: this.angle, halfHeight: HALF });
    else this.flat.innerHTML = flatBody(this.shape, this.dots, this.angle);

    const spots = this.dots.map(({ at }) => project(at, this.angle));
    this.sticks.innerHTML = edges.map(([a, b]) => `<line x1="${spots[a][0].toFixed(3)}" y1="${(-spots[a][1]).toFixed(3)}" x2="${spots[b][0].toFixed(3)}" y2="${(-spots[b][1]).toFixed(3)}"/>`).join('');
    this.balls.forEach((ball, i) => {
      const { name, r } = this.dots[i];
      const [x, y, near] = spots[i];
      ball.style.left = `${50 + (x / wide) * 50}%`;
      ball.style.top = `${50 - (y / HALF) * 50}%`;
      ball.style.zIndex = Math.round(near * 20) + 30;
      ball.style.setProperty('--r', (0.7 + ((r - LIMITS.r[0]) / (LIMITS.r[1] - LIMITS.r[0])) * 0.75).toFixed(3));
      if (ball.ariaLabel !== name) ball.ariaLabel = name;
    });
  }
}

customElements.define('dot-toy', DotToy);
