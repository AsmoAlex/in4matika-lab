/* in4 — воксельний мініробот у худі.
   Потрібен глобальний THREE (r128). Використання:
     const r = In4Robot.mount(el, {hoodie:'orange', accent:'teal', shoes:'yellow', emotion:'happy'});
     r.set({emotion:'love'});  r.destroy();
     const png = In4Robot.snapshot({...}, 256);   // картинка для рейтингу
*/
(function () {
  /* [назва, колір, рівень відкриття]. На 1 рівні — 5 базових */
  const COLORS = {
    blue: ['Синій', '#3a5ff0', 1], orange: ['Помаранчевий', '#ff7a1a', 1], lime: ['Салатовий', '#b9e83a', 1],
    white: ['Білий', '#eef0f4', 1], black: ['Чорний', '#1c1e23', 1],
    red: ['Червоний', '#ff4632', 2], pink: ['Рожевий', '#f2559b', 3], teal: ['Бірюзовий', '#18b8b0', 4],
    yellow: ['Жовтий', '#ffc928', 5], sky: ['Небесний', '#6ec6ff', 6], violet: ['Фіолетовий', '#9b7bf0', 7],
    mint: ['М\'ятний', '#7fe3b8', 8]
  };
  const ANTHRACITE = '#30343b', SCREEN = '#0b0f16', GLOW = '#4fd6ff';

  /* Емоції: піксельні картинки 16×10 на екрані. '#' — світиться, 'p' — рожевий, 'y' — золотий */
  const E = {
    normal:  { name: 'Спокій', lvl: 1, px: ['................', '................', '....#......#....', '....#......#....', '....#......#....', '....#......#....', '................', '................', '................', '................'] },
    happy:   { name: 'Радість', lvl: 1, px: ['................', '................', '................', '...#.......#....', '..#.#.....#.#...', '.#...#...#...#..', '................', '................', '................', '................'] },
    love:    { name: 'Закоханість', lvl: 1, px: ['................', '..pp.pp..pp.pp..', '.ppppppppppppp..', '.ppppppppppppp..', '..ppppp..ppppp..', '...ppp....ppp...', '....p......p....', '................', '................', '................'] },
    wow:     { name: 'Захват', lvl: 1, px: ['................', '...#........#...', '...#........#...', '.#####....#####.', '...#........#...', '...#........#...', '................', '................', '................', '................'] },
    sleepy:  { name: 'Сонний', lvl: 1, px: ['..............#.', '.............#..', '..............##', '................', '..####...####...', '................', '................', '................', '................', '................'] },
    angry:   { name: 'Злий', lvl: 3, px: ['................', '.##..........##.', '..###......###..', '...####..####...', '...####..####...', '....##....##....', '................', '................', '................', '................'] },
    dizzy:   { name: 'Запаморочення', lvl: 4, px: ['................', '..####...####...', '.#....#.#....#..', '.#.##.#.#.##.#..', '.#..#.#.#..#.#..', '..##..#..##..#..', '......#......#..', '................', '................', '................'] },
    rich:    { name: 'Багатій', lvl: 5, px: ['................', '..yyy.....yyy...', '.y.y.y...y.y.y..', '.y.yy....y.yy...', '..yy.y....yy.y..', '.y.y.y...y.y.y..', '..yyy.....yyy...', '................', '................', '................'] },
    confused:{ name: 'Що?', lvl: 6, px: ['...........###..', '..............#.', '............##..', '............#...', '..####..........', '...........##...', '................', '................', '................', '................'] },
    wink:    { name: 'Підморгування', lvl: 7, px: ['................', '................', '...#............', '...#.......##...', '...#.........#..', '...#.......##...', '................', '................', '................', '................'] },
    cry:     { name: 'Сльози', lvl: 8, px: ['................', '................', '.#####...#####..', '..#........#....', '..#........#....', '..#........#....', '..#........#....', '................', '................', '................'] },
    cool:    { name: 'Круть', lvl: 10, px: ['................', '................', '##############..', '.######.######..', '.######.######..', '..####...####...', '................', '................', '................', '................'] }
  };
  const BLINK = ['................', '................', '................', '................', '....##.....##...', '................', '................', '................', '................', '................'];

  function faceCanvas(c, emo, blink) {
    const W = 160, H = 100, s = 10;
    c.width = W; c.height = H;
    const g = c.getContext('2d');
    g.fillStyle = SCREEN; g.fillRect(0, 0, W, H);
    const px = blink ? BLINK : (E[emo] || E.normal).px;
    const col = { '#': GLOW, p: '#ff5fa2', y: '#ffc928' };
    g.shadowBlur = 14;
    px.forEach((row, y) => [...row].forEach((ch, x) => {
      if (col[ch]) { g.fillStyle = col[ch]; g.shadowColor = col[ch]; g.fillRect(x * s, y * s + 2, s - 1, s - 1); }
    }));
    // легкі «рядки» екрана
    g.shadowBlur = 0; g.fillStyle = 'rgba(255,255,255,.035)';
    for (let y = 0; y < H; y += 4) g.fillRect(0, y, W, 1);
    return c;
  }

  const hex = k => (COLORS[k] ? COLORS[k][1] : k) || '#888';
  const norm = o => Object.assign({ hoodie: 'blue', accent: 'lime', shoes: 'white', emotion: 'normal' }, o || {});
  /* мінімальний рівень, з якого доступний такий вигляд */
  const needLevel = o => { o = norm(o); return Math.max(...['hoodie', 'accent', 'shoes'].map(k => (COLORS[o[k]] || [0, 0, 1])[2]), (E[o.emotion] || E.normal).lvl); };

  function build(T, opts) {
    const o = norm(opts);
    const root = new T.Group(), rig = new T.Group(); root.add(rig);
    const mats = {
      hoodie: new T.MeshStandardMaterial({ color: hex(o.hoodie), roughness: .62, flatShading: true }),
      accent: new T.MeshStandardMaterial({ color: hex(o.accent), roughness: .55, flatShading: true }),
      shoes: new T.MeshStandardMaterial({ color: hex(o.shoes), roughness: .5, flatShading: true }),
      base: new T.MeshStandardMaterial({ color: ANTHRACITE, roughness: .7, flatShading: true }),
      sole: new T.MeshStandardMaterial({ color: '#f4f4f4', roughness: .6, flatShading: true })
    };
    const box = (w, h, d, m, x, y, z, par) => {
      const b = new T.Mesh(new T.BoxGeometry(w, h, d), mats[m]);
      b.position.set(x, y + h / 2, z); b.castShadow = true; b.receiveShadow = true;
      (par || rig).add(b); return b;
    };
    // ноги та взуття
    [-1.9, 1.9].forEach(x => {
      box(3, .6, 4.2, 'sole', x, 0, .5);
      box(3, 1.4, 4, 'shoes', x, .6, .45);
      box(2.4, 2.2, 2.4, 'base', x, 2, 0);
    });
    // тулуб-худі
    box(8, 5.2, 6, 'hoodie', 0, 4.2, 0);
    box(8.2, .8, 6.2, 'accent', 0, 5.2, 0);
    box(8.2, .8, 6.2, 'accent', 0, 6.6, 0);
    box(4.6, 1.6, .5, 'hoodie', 0, 4.9, 3.1);         // кишеня-кенгуру
    box(4.8, .3, .55, 'accent', 0, 6.5, 3.1);
    // руки
    const arms = [-1, 1].map(sx => {
      const a = new T.Group(); a.position.set(sx * 4.9, 9, 0); rig.add(a);
      box(1.8, 3.8, 2.2, 'hoodie', 0, -3.8, 0, a);
      box(1.9, .6, 2.3, 'accent', 0, -3.4, 0, a);
      box(1.5, 1.1, 1.8, 'base', 0, -4.9, 0, a);
      return a;
    });
    // голова в капюшоні
    const head = new T.Group(); head.position.set(0, 9.4, 0); rig.add(head);
    box(11, 9, 9, 'hoodie', 0, 0, 0, head);
    box(9.4, 7.4, .6, 'base', 0, .8, 4.3, head);       // рамка обличчя
    const faceC = document.createElement('canvas');
    const tex = new T.CanvasTexture(faceCanvas(faceC, o.emotion));
    tex.minFilter = T.LinearFilter;
    const screen = new T.Mesh(new T.PlaneGeometry(7.6, 5.6),
      new T.MeshBasicMaterial({ map: tex }));
    screen.position.set(0, 4.6, 4.62); head.add(screen);
    box(.5, 1.6, .5, 'accent', -1.6, -1.2, 4.3, head); // зав'язки капюшона
    box(.5, 1.3, .5, 'accent', 1.6, -.9, 4.3, head);
    // навушники
    [-1, 1].forEach(sx => {
      box(1.2, 3.6, 3.6, 'base', sx * 6.1, 2.4, 0, head);
      box(.9, 4.2, 1.3, 'accent', sx * 6.1, 6, 0, head);
    });
    box(13.1, 1, 1.3, 'accent', 0, 10.2, 0, head);

    return {
      root, rig, head, arms, mats, screen, tex, faceC, o,
      set(n) {
        Object.assign(this.o, n || {});
        ['hoodie', 'accent', 'shoes'].forEach(k => mats[k].color.set(hex(this.o[k])));
        this.face(false);
      },
      face(blink) { faceCanvas(faceC, this.o.emotion, blink); tex.needsUpdate = true; }
    };
  }

  function scene(T, w, h, transparent) {
    const renderer = new T.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: !!transparent });
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    renderer.setSize(w, h, false);
    renderer.shadowMap.enabled = true; renderer.shadowMap.type = T.PCFSoftShadowMap;
    const sc = new T.Scene();
    const cam = new T.OrthographicCamera(-12, 12, 12, -12, -100, 200);
    sc.add(new T.HemisphereLight(0xffffff, 0x8892b0, .85));
    const sun = new T.DirectionalLight(0xffffff, .75);
    sun.position.set(12, 30, 18); sun.castShadow = true; sun.shadow.mapSize.set(1024, 1024);
    Object.assign(sun.shadow.camera, { left: -16, right: 16, top: 16, bottom: -16, near: 1, far: 80 });
    sc.add(sun);
    const fill = new T.DirectionalLight(0xb9c6ff, .35); fill.position.set(-20, 10, 10); sc.add(fill);
    const ground = new T.Mesh(new T.CircleGeometry(9, 40), new T.ShadowMaterial({ opacity: .18 }));
    ground.rotation.x = -Math.PI / 2; ground.receiveShadow = true; sc.add(ground);
    return { renderer, sc, cam };
  }

  function frame(cam, w, h, ang) {
    const a = w / h, half = 16;
    if (a >= 1) { cam.left = -half * a; cam.right = half * a; cam.top = half; cam.bottom = -half; }
    else { cam.left = -half; cam.right = half; cam.top = half / a; cam.bottom = -half / a; }
    const r = 40, el = .42;
    cam.position.set(Math.sin(ang) * Math.cos(el) * r, 10 + Math.sin(el) * r, Math.cos(ang) * Math.cos(el) * r);
    cam.lookAt(0, 10, 0);
    cam.updateProjectionMatrix();
  }

  function mount(el, opts) {
    const T = window.THREE;
    if (!T) throw new Error('THREE не завантажено');
    const w = el.clientWidth || 300, h = el.clientHeight || 300;
    const { renderer, sc, cam } = scene(T, w, h, false);
    renderer.domElement.style.cssText = 'width:100%;height:100%;display:block;touch-action:pan-y;cursor:grab';
    el.appendChild(renderer.domElement);
    const bot = build(T, opts); sc.add(bot.root);
    let ang = .62, target = .62, drag = null, alive = true, nextBlink = 0, blinkUntil = 0, wave = 0;
    frame(cam, w, h, ang);
    const cv = renderer.domElement;
    cv.addEventListener('pointerdown', e => { drag = { x: e.clientX, a: target }; cv.style.cursor = 'grabbing'; cv.setPointerCapture(e.pointerId); });
    cv.addEventListener('pointermove', e => { if (drag) target = drag.a + (e.clientX - drag.x) * .012; });
    cv.addEventListener('pointerup', () => { drag = null; cv.style.cursor = 'grab'; });
    const ro = new ResizeObserver(() => { const W = el.clientWidth, H = el.clientHeight; if (W && H) { renderer.setSize(W, H, false); frame(cam, W, H, ang); } });
    ro.observe(el);
    const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
    const loop = n => {
      if (!alive) return;
      requestAnimationFrame(loop);
      const t = n / 1000;
      ang += (target - ang) * .12;
      if (!reduce) {
        bot.rig.position.y = Math.abs(Math.sin(t * 2.2)) * .35;
        bot.head.rotation.z = Math.sin(t * 1.1) * .04;
        bot.arms[0].rotation.x = Math.sin(t * 2.2) * .12;
        bot.arms[1].rotation.x = -Math.sin(t * 2.2) * .12;
        if (wave > n) bot.arms[1].rotation.z = .6 + Math.sin(t * 14) * .35; else bot.arms[1].rotation.z = 0;
        if (n > nextBlink && ['normal', 'happy', 'wow'].includes(bot.o.emotion)) { blinkUntil = n + 130; nextBlink = n + 2600 + Math.random() * 2400; bot.face(true); }
        if (blinkUntil && n > blinkUntil) { blinkUntil = 0; bot.face(false); }
      }
      frame(cam, cv.width, cv.height, ang);
      renderer.render(sc, cam);
    };
    requestAnimationFrame(loop);
    return {
      set(o) { bot.set(o); },
      get() { return Object.assign({}, bot.o); },
      wave() { wave = performance.now() + 1200; },
      spin() { target += Math.PI * 2; },
      destroy() { alive = false; ro.disconnect(); renderer.dispose(); cv.remove(); }
    };
  }

  /* Одна спільна сцена для картинок (рейтинг, магазин) — без зайвих WebGL-контекстів */
  let shared = null;
  const cache = new Map();
  function snapshot(opts, size) {
    const T = window.THREE; if (!T) return '';
    size = size || 200;
    const o = norm(opts), key = [o.hoodie, o.accent, o.shoes, o.emotion, size].join('|');
    if (cache.has(key)) return cache.get(key);
    if (!shared) { shared = scene(T, size, size, true); shared.bot = build(T, o); shared.sc.add(shared.bot.root); }
    shared.renderer.setPixelRatio(1); shared.renderer.setSize(size, size, false);
    shared.bot.set(o); frame(shared.cam, size, size, .62);
    shared.renderer.render(shared.sc, shared.cam);
    const url = shared.renderer.domElement.toDataURL('image/png');
    cache.set(key, url);
    return url;
  }

  window.In4Robot = { COLORS, EMOTIONS: E, mount, snapshot, needLevel };
})();
