const still = globalThis.matchMedia?.('(prefers-reduced-motion: reduce)');

/** The last caption that has started, or nothing before the first one. */
export const captionAt = (captions, time) => captions.findLast(({ at }) => at <= time)?.text;

if (globalThis.customElements && !customElements.get('street-clip')) {
  customElements.define('street-clip', class extends HTMLElement {
    connectedCallback() {
      const video = this.querySelector('video'), line = this.querySelector('.line');
      const play = this.querySelector('[data-play]'), larger = this.querySelector('[data-larger]');
      const captions = JSON.parse(this.dataset.captions);
      // Set by the visitor, and kept when the clip leaves the screen and comes back.
      let wanted = !still.matches;
      video.controls = false;
      this.querySelector('.set').hidden = false;

      const start = () => video.play().catch(() => {});
      const toggle = () => {
        wanted = video.paused;
        if (wanted) start();
        else video.pause();
      };
      play.addEventListener('click', toggle);
      video.addEventListener('click', toggle);
      for (const event of ['play', 'pause']) video.addEventListener(event, () => (play.textContent = video.paused ? 'Play' : 'Pause'));
      video.addEventListener('timeupdate', () => {
        const text = captionAt(captions, video.currentTime);
        if (text && text !== line.textContent) line.textContent = text;
      });

      const open = video.requestFullscreen ?? video.webkitEnterFullscreen;
      larger.hidden = !open;
      larger.addEventListener('click', async () => {
        wanted = true;
        await start();
        open.call(video);
      });
      // Full screen covers the page's own buttons, so the browser's controls come back for it.
      document.addEventListener('fullscreenchange', () => (video.controls = document.fullscreenElement === video));

      this.watcher = new IntersectionObserver(([{ isIntersecting }]) => {
        if (!isIntersecting && document.fullscreenElement !== video) video.pause();
        else if (wanted) start();
      }, { threshold: 0.5 });
      this.watcher.observe(video);
      still.addEventListener('change', () => {
        if (still.matches) { wanted = false; video.pause(); }
      });
    }
    disconnectedCallback() {
      this.watcher?.disconnect();
    }
  });
}
