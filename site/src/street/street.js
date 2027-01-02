const isReduced = matchMedia('(prefers-reduced-motion: reduce)').matches;

// Streets below the first screen wait, lying flat, until the visitor reaches them.
if (!isReduced) {
  const arrivals = new IntersectionObserver(
    (entries) => {
      for (const { isIntersecting, target } of entries) {
        if (!isIntersecting) continue;
        target.classList.remove('is-waiting');
        arrivals.unobserve(target);
      }
    },
    { threshold: 0.35 },
  );
  for (const street of document.querySelectorAll('[data-fold]')) {
    if (street.getBoundingClientRect().top < innerHeight) continue;
    street.classList.add('is-waiting');
    arrivals.observe(street);
  }
}

for (const garland of document.querySelectorAll('[data-garland]')) {
  const balls = [...garland.querySelectorAll('.ball')];
  const light = (touched) => {
    balls.forEach((ball, index) => {
      ball.classList.toggle('is-lit', index === touched);
      ball.classList.toggle('is-near', touched >= 0 && Math.abs(index - touched) === 1);
    });
  };
  garland.addEventListener('pointerover', (event) => light(balls.indexOf(event.target.closest('.ball'))));
  garland.addEventListener('pointerleave', () => light(-1));
}

// The rows of a street slide a little against each other as the pointer moves and the page scrolls.
if (!isReduced) {
  const streets = [...document.querySelectorAll('[data-street]')].map((element) => ({ element, isVisible: false, look: 0, rise: 0 }));
  const visible = new IntersectionObserver((entries) => {
    for (const { target, isIntersecting } of entries) streets.find(({ element }) => element === target).isVisible = isIntersecting;
    wake();
  });
  let look = 0;
  let isAwake = false;
  const wake = () => {
    if (isAwake) return;
    isAwake = true;
    requestAnimationFrame(move);
  };
  const move = () => {
    isAwake = false;
    for (const street of streets) {
      if (!street.isVisible) continue;
      const { top, height } = street.element.getBoundingClientRect();
      // 0 while the whole street is on screen, and up to 1 as it leaves at the top.
      const rise = Math.min(1, Math.max(0, -top / height));
      street.look += (look - street.look) * 0.09;
      street.rise += (rise - street.rise) * 0.2;
      street.element.style.setProperty('--look', street.look.toFixed(3));
      street.element.style.setProperty('--rise', street.rise.toFixed(3));
      if (Math.abs(look - street.look) + Math.abs(rise - street.rise) > 0.004) wake();
    }
  };
  for (const { element } of streets) visible.observe(element);
  addEventListener('scroll', wake, { passive: true });
  addEventListener('pointermove', ({ clientX, pointerType }) => {
    if (pointerType !== 'mouse') return;
    look = (clientX / innerWidth) * 2 - 1;
    wake();
  });
}
