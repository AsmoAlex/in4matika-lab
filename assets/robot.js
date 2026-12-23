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

  /* Анімовані емоції (robot-new.js): сітка 32×20, draw(p, кадр), n кадрів, fps, still — кадр для картинок, bg — колір екрана */
  const INK = { '#': GLOW, p: '#ff5fa2', y: '#ffc928', w: '#ffffff', g: '#7dff9a', r: '#ff4632', o: '#ff8a1c', b: '#3a7bff', v: '#b18cff', d: '#2b6f8c', k: '#0b0f16' };
  function pen() {
    const a = new Array(640).fill('');
    const p = {
      a,
      s(x, y, c) { x = Math.round(x); y = Math.round(y); if (x >= 0 && x < 32 && y >= 0 && y < 20) a[y * 32 + x] = c === undefined ? '#' : c; },
      r(x, y, w, h, c) { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) p.s(x + i, y + j, c); },
      l(x0, y0, x1, y1, c, w) { const n = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0), 1) * 2; w = w || 1; for (let i = 0; i <= n; i++) p.r(Math.round(x0 + (x1 - x0) * i / n), Math.round(y0 + (y1 - y0) * i / n), w, w, c); },
      e(cx, cy, rx, ry, c) { for (let y = 0; y < 20; y++) for (let x = 0; x < 32; x++) if (((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1) p.s(x, y, c); },
      m(rows, x, y, c) { rows.forEach((row, j) => [...row].forEach((ch, i) => { if (ch !== '.' && ch !== ' ') p.s(x + i, y + j, ch === '#' ? c : ch); })); }
    };
    return p;
  }
  function faceHi(c, e, f, glow) {
    const W = 160, H = 100, s = 5, g = c.getContext('2d'), p = pen();
    c.width = W; c.height = H;
    e.draw(p, f);
    g.fillStyle = SCREEN; g.fillRect(0, 0, W, H);
    if (e.bg) { const q = g.createLinearGradient(0, 0, 0, H); q.addColorStop(0, e.bg[0]); q.addColorStop(1, e.bg[1]); g.fillStyle = q; g.fillRect(0, 0, W, H); }
    const col = Object.assign({}, INK, { '#': e.ink || glow || GLOW });
    // дешеве світіння: мала картинка, розтягнута зі згладжуванням
    const lo = faceHi.c || (faceHi.c = document.createElement('canvas')); lo.width = 32; lo.height = 20; const q = lo.getContext('2d');
    p.a.forEach((ch, i) => { if (ch && ch !== 'k') { q.fillStyle = col[ch]; q.fillRect(i % 32, i >> 5, 1, 1); } });
    g.globalAlpha = .5; g.imageSmoothingEnabled = true; g.drawImage(lo, -3, -3, W + 6, H + 6); g.globalAlpha = 1;
    p.a.forEach((ch, i) => { if (ch) { g.fillStyle = col[ch]; g.fillRect((i % 32) * s, (i >> 5) * s, s - .6, s - .6); } });
    g.fillStyle = 'rgba(255,255,255,.035)'; for (let y = 0; y < H; y += 4) g.fillRect(0, y, W, 1);
    return c;
  }

  function faceCanvas(c, emo, blink, glow, face, f) {
    const hi = !face && !blink && E[emo];
    if (hi && hi.draw) return faceHi(c, hi, f == null ? hi.still || 0 : f, glow);
    const W = 160, H = 100, s = 10;
    c.width = W; c.height = H;
    const g = c.getContext('2d');
    g.fillStyle = SCREEN; g.fillRect(0, 0, W, H);
    const px = face || (blink ? BLINK : (E[emo] || E.normal).px);
    const col = { '#': glow || GLOW, p: '#ff5fa2', y: '#ffc928', w: '#ffffff', g: '#7dff9a' };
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

  /* Костюми — повністю змінюють вигляд. Обличчя-екран з емоцією лишається. */
  const COSTUMES = {
    'costume-frog': { name: 'Робожаб', c: ['#5cc23c', '#3d8f27', '#3d8f27'], glow: '#b6ff6a', phones: false,
      extra(k) {
        [-1, 1].forEach(sx => {
          k.box(3.2, 3, 3, k.m('#5cc23c'), sx * 2.7, 8.6, .6, k.head);
          k.box(2.4, 2.2, .4, k.m('#ffffff'), sx * 2.7, 9.1, 2.15, k.head);
          k.box(1.2, 1.2, .3, k.m('#16161b'), sx * 2.7, 9.5, 2.4, k.head);
        });
        k.box(5, 3, .4, k.m('#b8f08f'), 0, 4.6, 3.05);
      } },
    'costume-ninja': { name: 'Кібер-ніндзя', c: ['#1c1e23', '#d8262c', '#1c1e23'], glow: '#ff6a5a', phones: false,
      extra(k) {
        k.box(11.4, 1.3, 9.4, 'accent', 0, 6.8, 0, k.head);
        [-1, 1].forEach(sx => { const t = k.box(1.1, .5, 4, 'accent', sx * 1.4, 6.9, -6.2, k.head); t.rotation.x = .35; t.rotation.y = sx * .25; });
        k.box(11.4, 2.2, .5, 'hoodie', 0, -.2, 4.55, k.head);
      } },
    'costume-pumpkin': { name: 'Пампкін', c: ['#ff8a1c', '#3c7d26', '#3c7d26'], glow: '#ffb020', phones: false, fx: 'rare', fxc: '#ffb020',
      extra(k) {
        const rib = k.m('#e0680a');
        [-3.6, 0, 3.6].forEach(x => { k.box(1, .4, 9.2, rib, x, 9, 0, k.head); k.box(1, 9.2, .4, rib, x, 0, -4.6, k.head); });
        [-1, 1].forEach(sx => k.box(.4, 9.2, 1, rib, sx * 5.6, 0, -1.5, k.head));
        k.box(1.4, 2.4, 1.4, k.m('#4f8a2c'), 0, 9, 0, k.head);
        const leaf = k.box(3, .4, 1.8, k.m('#6cc04a'), 1.8, 10.2, 0, k.head); leaf.rotation.z = -.35;
      } },
    'costume-mummy': { name: 'Мумійо', c: ['#e9dfc6', '#cdbf9c', '#cdbf9c'], glow: '#9dff6a', phones: false, fx: 'rare', fxc: '#9dff6a',
      extra(k) {
        const band = k.m('#f7f1e1');
        [[1.2, .12], [3.6, -.1], [8.3, .08]].forEach(([y, r]) => { const b = k.box(11.3, .8, 9.3, band, 0, y, 0, k.head); b.rotation.z = r; });
        [[4.6, -.08], [6.2, .1], [7.6, -.05]].forEach(([y, r]) => { const b = k.box(8.3, .7, 6.3, band, 0, y, 0); b.rotation.z = r; });
        const t = k.box(.8, 3, .3, band, 3.6, -1.6, 4.65, k.head); t.rotation.z = .25;
      } },
    'costume-astro': { name: 'Хьюстон', c: ['#f2f2f2', '#ff7a1a', '#f2f2f2'], glow: '#7ff0ff', phones: false, fx: 'rare', fxc: '#5fd8ff',
      extra(k) {
        k.box(6.4, 5.4, 2.4, k.m('#d9dde5'), 0, 4.6, -4.1);
        k.box(1.2, 3, 1.2, 'accent', -2, 5.8, -5.4);
        [-1, 1].forEach(sx => {
          k.box(1.8, 3.4, 1.8, k.m('#f2f2f2'), sx * 2.4, 9, -.5, k.head);
          k.box(1.9, .6, 1.9, 'accent', sx * 2.4, 10.1, -.5, k.head);
        });
        k.box(12, .6, .6, 'accent', 0, .4, 4.5, k.head);
        k.box(1.2, 1.2, .6, k.m('#d8262c'), -3, 4.9, 3.05);
        k.box(1.2, 1.2, .6, k.m('#3a5ff0'), -1.4, 4.9, 3.05);
      } },
    'costume-angler': { name: 'Глибоководна рибімба', c: ['#ff7d8f', '#e2546a', '#e2546a'], glow: '#ffe36b', phones: false, fx: 'epic', fxc: '#ffe36b',
      extra(k) {
        k.box(.5, 4, .5, 'accent', 0, 9, 1.6, k.head);
        k.box(.5, .5, 3.4, 'accent', 0, 12.8, 3.1, k.head);
        k.box(.4, 1.4, .4, 'accent', 0, 11.6, 4.6, k.head);
        const bulb = new k.T.Mesh(new k.T.SphereGeometry(.95, 16, 12), new k.T.MeshStandardMaterial({ color: '#fff3a6', emissive: '#ffd84a', emissiveIntensity: 1.2 }));
        bulb.position.set(0, 11.1, 4.6); k.head.add(bulb);
        k.tick(t => { bulb.material.emissiveIntensity = .9 + Math.sin(t * 3) * .45; bulb.scale.setScalar(1 + Math.sin(t * 3) * .08); });
        [-1, 1].forEach(sx => { const f = k.box(.5, 3.2, 3, 'accent', sx * 5.9, 2.4, -1, k.head); f.rotation.y = sx * .5; });
        const tail = k.box(.6, 3, 2.6, 'accent', 0, 4.6, -4.2); tail.rotation.x = -.4;
        [-1.7, 0, 1.7].forEach(x => k.box(.7, .8, .4, k.m('#ffffff'), x, -.2, 4.55, k.head));
      } },
    'costume-king': { name: 'Король класу', c: ['#7b4bd6', '#ffc928', '#ffc928'], glow: '#ffd84a', phones: false, fx: 'legend', fxc: '#ffd84a',
      extra(k) {
        const gold = k.m('#ffc928', '#7a5200'), gem = k.m('#ff3355', '#550011');
        k.box(8.6, 1.4, 7.6, gold, 0, 9, 0, k.head);
        [[-3.6, -3.1], [0, -3.1], [3.6, -3.1], [-3.6, 3.1], [0, 3.1], [3.6, 3.1]].forEach(([x, z]) => k.box(1.3, 1.8, 1.3, gold, x, 10.4, z, k.head));
        k.box(1.2, 1.2, .3, gem, 0, 9.1, 3.9, k.head);
        const cape = k.box(9.6, 8.8, .6, k.m('#c8102e'), 0, 1.4, -3.4); cape.rotation.x = .08;
        k.box(9.8, .9, 6.6, k.m('#ffffff'), 0, 8.6, 0);
      } },
    'costume-elf': { name: 'Ельф-бот', c: ['#2f9e44', '#e03131', '#e03131'], glow: '#9dff8a', phones: false,
      extra(k) {
        const skin = k.m('#ffd2a8');
        [-1, 1].forEach(sx => { const e = k.box(3.8, 1.8, 1.4, skin, sx * 7, 4.2, .5, k.head); e.rotation.z = sx * .5; const tip = k.box(1.8, 1.1, 1.1, skin, sx * 8.7, 5.8, .5, k.head); tip.rotation.z = sx * .9; });
        const hat = new k.T.Group(); hat.position.set(0, 9, 0); hat.rotation.z = -.18; k.head.add(hat);
        k.box(11.4, 1.4, 9.4, k.m('#ffffff'), 0, -.3, 0, hat);
        [[9.6, 7.8, '#2f9e44'], [7.6, 6, '#e03131'], [5.6, 4.4, '#2f9e44'], [3.8, 3, '#e03131'], [2.2, 1.8, '#2f9e44']].forEach(([w, d, c], i) => k.box(w, 1.6, d, k.m(c), i * .9, 1.1 + i * 1.6, 0, hat));
        const bell = k.box(1.4, 1.4, 1.4, k.m('#ffc928', '#7a5200'), 5.4, 8.6, 0, hat);
        k.tick(t => { bell.rotation.z = Math.sin(t * 6) * .4; });
        [-2.4, 0, 2.4].forEach(x => k.box(1.6, 1.2, .5, 'accent', x, 8.4, 3.1));
      } },
    'costume-nicholas': { name: 'Кібер-Миколай', c: ['#d42a2a', '#ffffff', '#1c1e23'], glow: '#ffe9c2', phones: false, fx: 'rare', fxc: '#ffffff',
      extra(k) {
        const fur = k.m('#ffffff'), red = k.m('#d42a2a');
        k.box(11.6, 1.6, 9.6, fur, 0, 8.4, 0, k.head);
        const hat = new k.T.Group(); hat.position.set(0, 10, 0); k.head.add(hat);
        k.box(9.6, 2.4, 8, red, 0, 0, 0, hat);
        const tip = k.box(5.6, 2, 5, red, 2.4, 1.6, 0, hat); tip.rotation.z = -.5;
        const pom = k.box(2.2, 2.2, 2.2, fur, 6, .4, 0, hat);
        k.tick(t => { hat.rotation.z = Math.sin(t * 2) * .05; pom.position.y = .4 + Math.sin(t * 2.4) * .25; });
        k.box(9, 3.6, 1.2, fur, 0, -3.4, 4.6, k.head);
        k.box(5, 1.6, 1.2, fur, 0, -4.8, 4.9, k.head);
        k.box(8.3, 1.1, 6.3, k.m('#1c1e23'), 0, 5.3, 0);
        k.box(1.8, 1.4, .5, k.m('#ffc928', '#7a5200'), 0, 5.15, 3.2);
      } },
    'costume-67': { name: '67', c: ['#e8b04a', '#ff2fa8', '#ffe14d'], glow: '#ff7ad1', phones: false, fx: 'epic', fxc: '#ff2fa8', anim: '67',
      extra(k) {
        // леопардова текстура
        const cv = document.createElement('canvas'); cv.width = cv.height = 128;
        const g = cv.getContext('2d'); g.fillStyle = '#e8b04a'; g.fillRect(0, 0, 128, 128);
        let seed = 7; const rnd = () => (seed = (seed * 9301 + 49297) % 233280) / 233280;
        for (let i = 0; i < 22; i++) {
          const x = rnd() * 128, y = rnd() * 128, r = 6 + rnd() * 6;
          g.fillStyle = '#3a2410'; g.beginPath(); g.ellipse(x, y, r, r * .8, rnd() * 3, 0, 7); g.fill();
          g.fillStyle = '#c98a2c'; g.beginPath(); g.ellipse(x, y, r * .55, r * .42, 0, 0, 7); g.fill();
        }
        const tx = new k.T.CanvasTexture(cv); tx.wrapS = tx.wrapT = k.T.RepeatWrapping;
        k.mats.hoodie.map = tx; k.mats.hoodie.color.set('#ffffff'); k.mats.hoodie.needsUpdate = true;
        // великі «6» і «7» на голові
        const D = { 6: ['.###.', '#....', '#....', '####.', '#...#', '#...#', '.###.'], 7: ['#####', '....#', '...#.', '..#..', '..#..', '.#...', '.#...'] };
        const s = .82;
        [['6', -2.6, '#ff2fa8', '#5a0033'], ['7', 2.6, '#2fe0ff', '#003a55']].forEach(([d, ox, c, em]) => {
          const mat = k.m(c, em);
          D[d].forEach((row, y) => [...row].forEach((ch, x) => { if (ch === '#') k.box(s, s, 1.2, mat, ox + (x - 2) * s, 9.2 + (6 - y) * s, 0, k.head); }));
        });
      } },
    'costume-icezombie': { name: 'Крижаний зомбі', c: ['#9fdcff', '#e8f8ff', '#6fb6e0'], glow: '#c9f6ff', phones: false, fx: 'epic', fxc: '#bff2ff', anim: 'zombie',
      face: ['................', '................', '..##......#.#...', '..##.......#....', '..........#.#...', '................', '..#.#.#.#.#.#...', '...#.#.#.#.#....', '................', '................'],
      extra(k) {
        ['hoodie', 'accent'].forEach(n => { const m = k.mats[n]; m.transparent = true; m.opacity = .88; m.emissive.set('#3aa6e0'); m.emissiveIntensity = .22; m.roughness = .15; m.metalness = .1; });
        const ice = k.m('#e8fbff', '#4ab8ff');
        [[-4.2, 2.2], [-2, 1.4], [0, 2.6], [1.8, 1.6], [4, 2.4]].forEach(([x, h]) => { const c = k.box(.9, h, .9, ice, x, -h, 4.1, k.head); c.position.y = -h / 2; });
        [[-4, 1.8], [3.6, 1.2]].forEach(([x, h]) => { const c = k.box(.8, h, .8, ice, x, 0, 0); c.position.set(x, 4.2 - h / 2, 2.9); });
        const crack = k.m('#ffffff');
        k.box(.3, 3, .3, crack, -4.6, 2, 4.55, k.head).rotation.z = .4;
        k.box(.3, 2.4, .3, crack, 3.8, 5.6, 4.55, k.head).rotation.z = -.5;
      } },
    'costume-wizard': { name: 'Магістр Бамбалейо', c: ['#3b4a9f', '#ffc928', '#2a2f4a'], glow: '#9fe8ff', phones: false, fx: 'legend', fxc: '#8fe3ff', anim: 'wizard',
      extra(k) {
        const robe = k.mats.hoodie, star = k.m('#ffc928', '#7a5200'), beard = k.m('#f1f1f1'), staffM = k.m('#7a4a22');
        k.box(9, 8.6, 7, robe, 0, .3, 0);
        [[-3, 2.6], [2.4, 5.6], [-1.6, 6.8], [3, 1.6]].forEach(([x, y]) => k.box(.8, .8, .3, star, x, y, 3.55));
        k.box(14, .7, 13, robe, 0, 8.7, 0, k.head);
        const hat = new k.T.Group(); hat.position.set(0, 9.3, 0); hat.rotation.z = .12; hat.rotation.x = -.06; k.head.add(hat);
        [[9, 1.7], [7, 1.7], [5.2, 1.6], [3.6, 1.5], [2.2, 1.4]].forEach(([w, h], i) => k.box(w, h, w, robe, i * .45, i * 1.55, 0, hat));
        k.box(9.2, .8, 9.2, star, 0, .2, 0, hat);
        k.box(8.4, 3.2, 1.2, beard, 0, -3, 4.65, k.head);
        k.box(5.6, 3.4, 1.2, beard, 0, -6, 4.75, k.head);
        k.box(2.6, 2.4, 1.2, beard, 0, -8.2, 4.85, k.head);
        // посох у правій руці з магічним кристалом
        const staff = new k.T.Group(); staff.position.set(1.3, -4.9, 1.6); k.arms[1].add(staff);
        k.box(.9, 15, .9, staffM, 0, -3, 0, staff);
        k.box(1.3, 1.3, 1.3, star, 0, 11.4, 0, staff);
        const crys = new k.T.Mesh(new k.T.OctahedronGeometry(1.7, 0), new k.T.MeshStandardMaterial({ color: '#c9f6ff', emissive: '#3fd0ff', emissiveIntensity: 1.3, roughness: .1 }));
        crys.position.set(0, 13.6, 0); staff.add(crys);
        const orb = new k.T.Group(); orb.position.set(0, 13.6, 0); staff.add(orb);
        const spk = [];
        for (let i = 0; i < 10; i++) { const p = new k.T.Mesh(new k.T.BoxGeometry(.45, .45, .45), new k.T.MeshBasicMaterial({ color: i % 2 ? '#8fe3ff' : '#ffffff', transparent: true })); orb.add(p); spk.push(p); }
        k.tick(t => {
          crys.rotation.y = t * 1.6; crys.material.emissiveIntensity = 1.1 + Math.sin(t * 4) * .5;
          spk.forEach((p, i) => { const a = t * 2.2 + i / spk.length * Math.PI * 2, r = 2.2 + Math.sin(t * 3 + i) * .5; p.position.set(Math.cos(a) * r, Math.sin(t * 2 + i) * 1.4, Math.sin(a) * r); p.rotation.set(t * 3, t * 2, 0); p.material.opacity = .55 + .45 * Math.sin(t * 5 + i); });
        });
      } },
    'costume-kawaii': { name: 'Аніме-няшка', c: ['#ffb3d6', '#ffffff', '#ff7eb9'], glow: '#ff8fd0', phones: false, fx: 'rare', fxc: '#ff8cc6', anim: 'kawaii',
      extra(k) {
        const pink = k.m('#ff4fa0'), soft = k.m('#ffd6ea'), white = k.m('#ffffff');
        // котячі вушка
        [-1, 1].forEach(sx => {
          k.box(2.8, 1.4, 2.2, 'hoodie', sx * 3.4, 9, 0, k.head);
          k.box(2, 1.2, 1.8, 'hoodie', sx * 3.4, 10.4, 0, k.head);
          k.box(1.1, 1, 1.3, 'hoodie', sx * 3.4, 11.6, 0, k.head);
          k.box(1.5, 1.8, .3, soft, sx * 3.4, 9.3, 1.12, k.head);
        });
        // великий бант
        const bow = new k.T.Group(); bow.position.set(0, 10.1, 3.9); bow.scale.setScalar(1.35); k.head.add(bow);
        k.box(1.3, 1.3, 1.1, pink, 0, -.65, 0, bow);
        const wl = k.box(2.4, 2, .9, pink, -1.6, -1, 0, bow); wl.rotation.z = .25;
        const wr = k.box(2.4, 2, .9, pink, 1.6, -1, 0, bow); wr.rotation.z = -.25;
        k.tick(t => { bow.rotation.z = Math.sin(t * 3) * .07; });
        // рум'янець на рамці екрана
        [-1, 1].forEach(sx => k.box(1.5, .55, .2, k.m('#ff7eb9', '#ff3d8e'), sx * 2.9, 1.0, 4.62, k.head));
        // спідничка-рюші
        k.box(9.4, .9, 7.4, white, 0, 3.5, 0);
        k.box(9.9, .55, 7.9, soft, 0, 3.15, 0);
        // сердечка, що злітають
        const H = ['.#.#.', '#####', '#####', '.###.', '..#..'], hs = [];
        for (let n = 0; n < 6; n++) {
          const g = new k.T.Group(), mat = new k.T.MeshBasicMaterial({ color: n % 2 ? '#ff5fa2' : '#ffb3d6', transparent: true });
          H.forEach((row, y) => [...row].forEach((ch, x) => { if (ch === '#') { const b = new k.T.Mesh(new k.T.BoxGeometry(.32, .32, .32), mat); b.position.set((x - 2) * .32, (4 - y) * .32, 0); g.add(b); } }));
          g.userData = { a: n / 6 * Math.PI * 2, off: n / 6 }; k.rig.add(g); hs.push(g);
        }
        k.tick(t => hs.forEach(g => { const u = g.userData, ph = (t * .28 + u.off) % 1; g.position.set(Math.cos(u.a + t * .4) * 8.5, 6 + ph * 16, Math.sin(u.a + t * .4) * 5); g.children[0].material.opacity = Math.sin(ph * Math.PI); g.rotation.y = Math.sin(t * 2 + u.a) * .5; }));
      } },
    'costume-kpop': { name: 'K-pop Айдол', c: ['#f3f0fb', '#9b7bff', '#ffffff'], glow: '#d7b8ff', phones: false, fx: 'epic', fxc: '#c9a7ff', anim: 'kpop',
      extra(k) {
        const hA = k.m('#c8b4ff'), hB = k.m('#9ff0dc'), dark = k.m('#2a2a30');
        // волосся: лавандове з м'ятним пасмом
        k.box(11.9, 1.7, 9.9, hA, 0, 8.6, -.1, k.head);
        k.box(11.9, 6.2, 1.4, hA, 0, 2.9, -4.95, k.head);
        [-1, 1].forEach(sx => { k.box(1.2, 6, 7.4, hA, sx * 6.05, 3.2, -1, k.head); k.box(1.2, 6.4, 1.6, sx < 0 ? hB : hA, sx * 6.05, .6, 3.6, k.head); });
        k.box(1.3, 1.8, 10, hB, -2.6, 8.6, -.1, k.head);
        [[-3.6, -2.2, .18, hA, 1.2], [-.6, -2.6, -.1, hA, 1.6], [2.6, -2, -.22, hA, 1.3], [-2.2, 1.2, .1, hB, 1], [1.2, 1.6, -.15, hA, 1.2], [3.9, .6, -.3, hA, .9]]
          .forEach(([x, z, r, m, h]) => { const b = k.box(3.3, h, 3.2, m, x, 10, z, k.head); b.rotation.z = r; });
        [[-4.1, hA, -.25], [-1.9, hB, -.2], [.3, hA, -.15], [2.5, hA, -.1], [4.4, hB, -.05]].forEach(([x, m, r]) => { const b = k.box(2.4, 1.5, .9, m, x, 7.75, 4.85, k.head); b.rotation.z = r; });
        // гарнітура-мікрофон
        k.box(.35, .35, 4.6, dark, 5.95, 2.3, 2.2, k.head);
        k.box(2.2, .35, .35, dark, 4.9, 2.3, 4.5, k.head);
        k.box(.8, .8, .8, k.m('#3a3a44', '#6b4bff'), 3.6, 1.95, 4.6, k.head);
        // сценічний піджак: лацкани й блискітки
        [-1, 1].forEach(sx => k.box(.6, 4.6, .3, 'accent', sx * 1.7, 4.4, 3.05));
        const seq = k.m('#e7dcff', '#b48cff');
        [[-3, 7.6], [2.9, 6.4], [-2.6, 5.2], [3.1, 8.3], [0, 8.6]].forEach(([x, y]) => k.box(.45, .45, .2, seq, x, y, 3.08));
      } },
    'costume-rock': { name: 'Неформал', c: ['#1d1d24', '#e0245e', '#111114'], glow: '#ff3d7f', phones: false, fx: 'rare', fxc: '#ff3d7f', anim: 'rock',
      extra(k) {
        const hair = k.m('#d4145a'), black = k.m('#16161b');
        const silver = new k.T.MeshStandardMaterial({ color: '#dfe3ea', metalness: .9, roughness: .25 });
        // малинове волосся з довгим чубчиком на один бік
        k.box(11.9, 1.9, 9.9, hair, 0, 8.6, -.1, k.head);
        k.box(11.9, 8.6, 1.4, hair, 0, -.4, -4.95, k.head);
        k.box(1.3, 8.4, 9, hair, -6.05, .2, -.25, k.head);
        k.box(1.3, 1.95, 10, black, 3.2, 8.6, -.1, k.head);
        [[-3.8, -2, .35], [-1.6, .6, .15], [.6, -2.4, -.1], [2.4, 1, -.3], [-.4, 2.6, .05], [3.8, -1.2, -.45]].forEach(([x, z, r], i) => {
          const sp = k.box(1.6, 2.6, 1.6, hair, x, 10.2, z, k.head); sp.rotation.z = r; sp.rotation.x = z * .06;
          k.box(.9, .9, .9, i % 2 ? black : hair, x - r * 2.2, 12.4, z, k.head).rotation.z = r;
        });
        const f1 = k.box(5.4, 1.7, .9, hair, -2.4, 7.5, 4.85, k.head); f1.rotation.z = .12;
        k.box(2.2, 1.8, .9, hair, -4.2, 5.9, 4.85, k.head);
        k.box(1.2, 1.4, .9, hair, -4.7, 4.5, 4.85, k.head);
        // пірсинг: гвоздики та кільце у вусі, гвоздик на рамці
        [[6.4, 1.6], [5.6, 2.2]].forEach(([y, z]) => k.box(.38, .38, .38, silver, 5.68, y, z, k.head));
        const ring = new k.T.Mesh(new k.T.TorusGeometry(.5, .13, 8, 20), silver); ring.position.set(5.75, 4.4, 2.3); ring.rotation.y = Math.PI / 2; k.head.add(ring);
        k.box(.35, .35, .3, silver, 3.9, 7.3, 4.62, k.head);
        // пояс із заклепками і ланцюжок
        k.box(8.4, .6, 6.4, black, 0, 4.15, 0);
        [-3, -1.5, 0, 1.5, 3].forEach(x => k.box(.42, .42, .25, silver, x, 4.22, 3.22));
        for (let i = 0; i < 7; i++) { const a = i / 6 * Math.PI; k.box(.32, .32, .32, silver, 2.2 + Math.sin(a) * .2 + i * .25, 4.0 - Math.sin(a) * 1.1, 3.3); }
        // шипи на плечах
        k.arms.forEach(a => [-.55, .55].forEach(z => { const sp = new k.T.Mesh(new k.T.ConeGeometry(.42, 1.1, 4), silver); sp.position.set(0, .5, z); sp.castShadow = true; a.add(sp); }));
      } }
  };

  /* Спецефекти рідкісності: rare — іскри, epic — + світне кільце, legend — + промінь і орбіта */
  function addFx(T, root, kind, color, ticks) {
    const g = new T.Group(); root.add(g);
    const n = kind === 'legend' ? 26 : kind === 'epic' ? 18 : 11;
    const parts = [];
    for (let i = 0; i < n; i++) {
      const sz = .35 + (i % 3) * .15;
      const p = new T.Mesh(new T.BoxGeometry(sz, sz, sz), new T.MeshBasicMaterial({ color: i % 4 === 0 ? '#ffffff' : color, transparent: true, depthWrite: false }));
      const a = i / n * Math.PI * 2 + i, r = 6.5 + (i % 4) * 1.3;
      p.userData = { a, r, sp: .6 + (i % 5) * .15, off: (i * 0.37) % 1 };
      g.add(p); parts.push(p);
    }
    let ring = null, beam = null, halo = null;
    if (kind !== 'rare') {
      ring = new T.Mesh(new T.RingGeometry(6.2, 7.6, 48), new T.MeshBasicMaterial({ color, transparent: true, opacity: .55, side: T.DoubleSide, depthWrite: false }));
      ring.rotation.x = -Math.PI / 2; ring.position.y = .08; g.add(ring);
    }
    if (kind === 'legend') {
      beam = new T.Mesh(new T.CylinderGeometry(6.4, 7.4, 26, 32, 1, true), new T.MeshBasicMaterial({ color, transparent: true, opacity: .12, side: T.DoubleSide, depthWrite: false }));
      beam.position.y = 13; g.add(beam);
      halo = new T.Group(); halo.position.y = 22.5; g.add(halo);
      for (let i = 0; i < 8; i++) { const c = new T.Mesh(new T.BoxGeometry(.8, .8, .8), new T.MeshBasicMaterial({ color })); const a = i / 8 * Math.PI * 2; c.position.set(Math.cos(a) * 3.2, 0, Math.sin(a) * 3.2); halo.add(c); }
    }
    ticks.push(t => {
      parts.forEach(p => {
        const u = p.userData, k2 = (t * u.sp * .18 + u.off) % 1;
        p.position.set(Math.cos(u.a + t * .3) * u.r, k2 * 22, Math.sin(u.a + t * .3) * u.r);
        p.material.opacity = Math.sin(k2 * Math.PI) * .95;
        p.rotation.set(t * 2 + u.a, t * 1.5, 0);
      });
      if (ring) { const s = 1 + Math.sin(t * 2.4) * .06; ring.scale.set(s, s, s); ring.material.opacity = .4 + Math.sin(t * 2.4) * .2; }
      if (beam) beam.material.opacity = .09 + Math.sin(t * 1.7) * .05;
      if (halo) { halo.rotation.y = t * 1.2; halo.position.y = 22.5 + Math.sin(t * 2) * .4; }
    });
  }

  function build(T, opts) {
    const o = norm(opts);
    const cos = COSTUMES[o.costume] || null;
    const root = new T.Group(), rig = new T.Group(); root.add(rig);
    const mats = {
      hoodie: new T.MeshStandardMaterial({ color: cos ? cos.c[0] : hex(o.hoodie), roughness: .62, flatShading: true }),
      accent: new T.MeshStandardMaterial({ color: cos ? cos.c[1] : hex(o.accent), roughness: .55, flatShading: true }),
      shoes: new T.MeshStandardMaterial({ color: cos ? cos.c[2] : hex(o.shoes), roughness: .5, flatShading: true }),
      base: new T.MeshStandardMaterial({ color: ANTHRACITE, roughness: .7, flatShading: true }),
      sole: new T.MeshStandardMaterial({ color: '#f4f4f4', roughness: .6, flatShading: true })
    };
    const box = (w, h, d, m, x, y, z, par) => {
      const b = new T.Mesh(new T.BoxGeometry(w, h, d), typeof m === 'string' ? mats[m] : m);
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
    const plain = !!(cos && cos.plain);               // plain — костюм без деталей худі
    if (!plain) {
      box(8.2, .8, 6.2, 'accent', 0, 5.2, 0);
      box(8.2, .8, 6.2, 'accent', 0, 6.6, 0);
      box(4.6, 1.6, .5, 'hoodie', 0, 4.9, 3.1);       // кишеня-кенгуру
      box(4.8, .3, .55, 'accent', 0, 6.5, 3.1);
    }
    // руки
    const arms = [-1, 1].map(sx => {
      const a = new T.Group(); a.position.set(sx * 4.9, 9, 0); rig.add(a);
      box(1.8, 3.8, 2.2, 'hoodie', 0, -3.8, 0, a);
      if (!plain) box(1.9, .6, 2.3, 'accent', 0, -3.4, 0, a);
      box(1.5, 1.1, 1.8, 'base', 0, -4.9, 0, a);
      return a;
    });
    // голова в капюшоні
    const head = new T.Group(); head.position.set(0, 9.4, 0); rig.add(head);
    box(11, 9, 9, 'hoodie', 0, 0, 0, head);
    box(9.4, 7.4, .6, 'base', 0, .8, 4.3, head);       // рамка обличчя
    const faceC = document.createElement('canvas');
    const glow = cos && cos.glow, cface = cos && cos.face;
    const tex = new T.CanvasTexture(faceCanvas(faceC, o.emotion, false, glow, cface));
    tex.minFilter = T.LinearFilter;
    const screen = new T.Mesh(new T.PlaneGeometry(7.6, 5.6),
      new T.MeshBasicMaterial({ map: tex }));
    screen.position.set(0, 4.6, 4.62); head.add(screen);
    if (!plain) {
      box(.5, 1.6, .5, 'accent', -1.6, -1.2, 4.3, head); // зав'язки капюшона
      box(.5, 1.3, .5, 'accent', 1.6, -.9, 4.3, head);
    }
    // навушники
    if (!cos || cos.phones !== false) {
      [-1, 1].forEach(sx => {
        box(1.2, 3.6, 3.6, 'base', sx * 6.1, 2.4, 0, head);
        box(.9, 4.2, 1.3, 'accent', sx * 6.1, 6, 0, head);
      });
      box(13.1, 1, 1.3, 'accent', 0, 10.2, 0, head);
    }
    const ticks = [];
    if (cos) {
      const cache = {};
      const m = (c, em) => cache[c + (em || '')] || (cache[c + (em || '')] = new T.MeshStandardMaterial({ color: c, roughness: .55, flatShading: true, emissive: em || '#000000', emissiveIntensity: em ? .25 : 0 }));
      cos.extra({ T, box, head, rig, mats, m, arms, tick: f => ticks.push(f) });
      if (cos.fx) addFx(T, root, cos.fx, cos.fxc || '#ffffff', ticks);
    }
    const anim = cos && cos.anim;
    let fr = null;                                      // кадр анімованої емоції

    return {
      root, rig, head, arms, mats, screen, tex, faceC, o,
      cos: o.costume || null,
      tick(t) { ticks.forEach(f => f(t)); },
      /* рухи для дошки пошани: name, p — від 0 до 1 */
      act(name, p) {
        const e = Math.sin(p * Math.PI), a = arms, sm = p * p * (3 - 2 * p);
        if (name === 'combo') { const n = Math.floor(p * 4), k = Math.sin((p * 4 % 1) * Math.PI), i = n % 2; a[i].rotation.x = -1.6 * k; a[1 - i].rotation.x = -.7; a[i].rotation.z = 0; rig.rotation.y = (i ? -.45 : .45) * k; rig.position.z = 2.2 * k; rig.position.y = .5 * k; head.rotation.z = 0; }
        else if (name === 'upper') { const c = p < .35 ? Math.sin(p / .35 * Math.PI) : 0, u = p < .35 ? 0 : Math.sin((p - .35) / .65 * Math.PI); rig.scale.y = 1 - c * .14; rig.position.y = u * 5; a[1].rotation.x = .5 * c - 2.9 * Math.min(1, u * 1.6); a[1].rotation.z = 0; a[0].rotation.x = -.7; rig.rotation.y = u * .6; }
        else if (name === 'spin') { rig.rotation.y = sm * Math.PI * 4; a[0].rotation.x = a[1].rotation.x = 0; a[0].rotation.z = -1.45 * e; a[1].rotation.z = 1.45 * e; rig.position.y = e * 1.6; }
        else if (name === 'jump') { rig.position.y = Math.abs(Math.sin(p * Math.PI * 2)) * 4.2; a[0].rotation.x = a[1].rotation.x = 0; a[0].rotation.z = -2.6 * Math.min(1, e * 2); a[1].rotation.z = 2.6 * Math.min(1, e * 2); }
        else if (name === 'wave') { a[1].rotation.x = 0; a[1].rotation.z = Math.min(1, e * 2.4) * (2.35 + Math.sin(p * 34) * .32); head.rotation.z = -.1 * e; rig.rotation.y = .12 * e; }
        else if (name === 'flex') { const k = Math.min(1, e * 2); a[0].rotation.x = a[1].rotation.x = 0; a[0].rotation.z = -1.7 * k; a[1].rotation.z = 1.7 * k; rig.rotation.z = Math.sin(p * Math.PI * 6) * .09 * k; rig.position.y = Math.abs(Math.sin(p * Math.PI * 6)) * .7 * k; }
      },
      pose(t, waving) {
        rig.rotation.y = 0; rig.position.z = 0; rig.scale.y = 1;
        rig.position.y = Math.abs(Math.sin(t * 2.2)) * .35;
        head.rotation.z = Math.sin(t * 1.1) * .04;
        rig.rotation.z = 0; arms[0].rotation.z = 0; arms[1].rotation.z = 0;
        if (anim === 'zombie') {
          arms[0].rotation.x = -1.45 + Math.sin(t * 2) * .12; arms[1].rotation.x = -1.45 - Math.sin(t * 2) * .12;
          rig.rotation.z = Math.sin(t * 1.4) * .07; head.rotation.z = .12 + Math.sin(t * 1.4) * .08; rig.position.y = Math.abs(Math.sin(t * 1.4)) * .2;
        } else if (anim === '67') {
          const a = Math.sin(t * 7);
          arms[0].rotation.x = -1.25 + a * .45; arms[1].rotation.x = -1.25 - a * .45;
          rig.rotation.z = a * .04;
        } else if (anim === 'kawaii') {
          const c = Math.max(0, Math.sin(t * 1.3));
          arms[0].rotation.x = -.4 - c * 1.9; arms[1].rotation.x = -.4 - c * 1.9;
          arms[0].rotation.z = -c * .55; arms[1].rotation.z = c * .55;
          head.rotation.z = Math.sin(t * 1.6) * .14; rig.position.y = Math.abs(Math.sin(t * 2.6)) * .45;
        } else if (anim === 'kpop') {
          const ph = Math.floor(t * 1.4) % 4, e = Math.sin((t * 1.4 % 1) * Math.PI);
          if (ph === 0 || ph === 2) { arms[0].rotation.x = -2.9; arms[1].rotation.x = -2.9; arms[0].rotation.z = -.45; arms[1].rotation.z = .45; }
          else if (ph === 1) { arms[1].rotation.x = -1.5 - e * .3; arms[0].rotation.x = .2; arms[1].rotation.z = .3; }
          else { arms[0].rotation.x = -1.5 - e * .3; arms[1].rotation.x = .2; arms[0].rotation.z = -.3; }
          rig.rotation.z = Math.sin(t * 2.8) * .06; rig.position.y = Math.abs(Math.sin(t * 4.4)) * .5;
        } else if (anim === 'rock') {
          head.rotation.x = Math.max(0, Math.sin(t * 6)) * .16;
          arms[1].rotation.x = -2.8 + Math.sin(t * 6) * .12; arms[1].rotation.z = .25;
          arms[0].rotation.x = Math.sin(t * 3) * .15; rig.position.y = Math.max(0, Math.sin(t * 6)) * .3;
        } else if (typeof anim === 'function') {
          anim(t, { rig, head, arms });
        } else if (anim === 'wizard') {
          arms[0].rotation.x = Math.sin(t * 2.2) * .1; arms[1].rotation.x = -.15 + Math.sin(t * 1.3) * .05;
        } else {
          arms[0].rotation.x = Math.sin(t * 2.2) * .12; arms[1].rotation.x = -Math.sin(t * 2.2) * .12;
        }
        if (waving && anim !== 'wizard') arms[1].rotation.z = .6 + Math.sin(t * 14) * .35;
        const e = E[this.o.emotion];
        if (e && e.n > 1 && !cface && !this.still) { const f = Math.floor(t * (e.fps || 6)) % e.n; if (f !== fr) { fr = f; this.face(false); } }
        this.tick(t);
      },
      set(n) {
        Object.assign(this.o, n || {}); fr = null;
        if (!cos) ['hoodie', 'accent', 'shoes'].forEach(k => mats[k].color.set(hex(this.o[k])));
        this.face(false);
      },
      face(blink) { faceCanvas(faceC, this.o.emotion, blink, glow, cface, fr); tex.needsUpdate = true; }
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

  function frame(cam, w, h, ang, zoom) {
    const a = w / h, half = 16 / (zoom || 1);
    if (a >= 1) { cam.left = -half * a; cam.right = half * a; cam.top = half; cam.bottom = -half; }
    else { cam.left = -half; cam.right = half; cam.top = half / a; cam.bottom = -half / a; }
    const r = 40, el = .42;
    cam.position.set(Math.sin(ang) * Math.cos(el) * r, 10 + Math.sin(el) * r, Math.cos(ang) * Math.cos(el) * r);
    cam.lookAt(0, 10, 0);
    cam.updateProjectionMatrix();
  }

  /* x: { show: ['combo','wave'…] — рухи по колу, delay: с, zoom, fps } */
  const ACT_S = { combo: 1.5, upper: 1.2, spin: 1.3, jump: 1.3, wave: 1.9, flex: 1.7 };
  function mount(el, opts, x) {
    x = x || {};
    const T = window.THREE;
    if (!T) throw new Error('THREE не завантажено');
    const w = el.clientWidth || 300, h = el.clientHeight || 300;
    const { renderer, sc, cam } = scene(T, w, h, false);
    renderer.domElement.style.cssText = 'width:100%;height:100%;display:block;touch-action:pan-y;cursor:grab';
    el.appendChild(renderer.domElement);
    let bot = build(T, opts); sc.add(bot.root);
    const swap = o => { const n = Object.assign({}, bot.o, o); sc.remove(bot.root); bot = build(T, n); sc.add(bot.root); };
    let ang = .62, target = .62, drag = null, alive = true, nextBlink = 0, blinkUntil = 0, wave = 0;
    frame(cam, w, h, ang, x.zoom);
    const cv = renderer.domElement;
    cv.addEventListener('pointerdown', e => { drag = { x: e.clientX, a: target }; cv.style.cursor = 'grabbing'; cv.setPointerCapture(e.pointerId); });
    cv.addEventListener('pointermove', e => { if (drag) target = drag.a + (e.clientX - drag.x) * .012; });
    cv.addEventListener('pointerup', () => { drag = null; cv.style.cursor = 'grab'; });
    const ro = new ResizeObserver(() => { const W = el.clientWidth, H = el.clientHeight; if (W && H) { renderer.setSize(W, H, false); frame(cam, W, H, ang, x.zoom); } });
    ro.observe(el);
    const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
    // рухи по колу; поза екраном сцена не малюється; fps обмежує навантаження на слабких ПК
    let vis = true, lastN = 0, mv = null, mi = 0, next = performance.now() + (x.delay == null ? 1 : x.delay) * 1000;
    const io = 'IntersectionObserver' in window ? new IntersectionObserver(es => { vis = es[es.length - 1].isIntersecting; }) : null; if (io) io.observe(el);
    const loop = n => {
      if (!alive) return;
      requestAnimationFrame(loop);
      if (!vis || (x.fps && n - lastN < 1000 / x.fps - 2)) return;
      lastN = n;
      const t = n / 1000;
      ang += (target - ang) * .12;
      if (!reduce) {
        bot.pose(t, wave > n);
        if (x.show && !mv && n > next) mv = { a: x.show[mi++ % x.show.length], t: n };
        if (mv) { const p = (n - mv.t) / 1000 / ACT_S[mv.a]; if (p >= 1) { mv = null; next = n + 900 + Math.random() * 900; } else bot.act(mv.a, Math.max(0, p)); }
        if (n > nextBlink && !COSTUMES[bot.cos]?.face && ['normal', 'happy', 'wow'].includes(bot.o.emotion)) { blinkUntil = n + 130; nextBlink = n + 2600 + Math.random() * 2400; bot.face(true); }
        if (blinkUntil && n > blinkUntil) { blinkUntil = 0; bot.face(false); }
      }
      frame(cam, cv.width, cv.height, ang, x.zoom);
      renderer.render(sc, cam);
    };
    requestAnimationFrame(loop);
    return {
      set(o) { if (o && 'costume' in o && (o.costume || null) !== bot.cos) swap(o); else bot.set(o); },
      get() { return Object.assign({}, bot.o); },
      wave() { wave = performance.now() + 1200; },
      spin() { target += Math.PI * 2; },
      act(a) { if (ACT_S[a] && !reduce) mv = { a, t: performance.now() }; },
      destroy() { alive = false; ro.disconnect(); io && io.disconnect(); renderer.dispose(); renderer.forceContextLoss && renderer.forceContextLoss(); cv.remove(); }
    };
  }

  /* Одна спільна сцена для картинок (рейтинг, магазин) — без зайвих WebGL-контекстів */
  let shared = null;
  const cache = new Map();
  function snapshot(opts, size, ang) {
    const T = window.THREE; if (!T) return '';
    size = size || 200;
    const o = norm(opts), key = [o.hoodie, o.accent, o.shoes, o.emotion, o.costume || '', size, ang || ''].join('|');
    if (cache.has(key)) return cache.get(key);
    if (!shared) { shared = scene(T, size, size, true); shared.bot = build(T, o); shared.sc.add(shared.bot.root); }
    shared.renderer.setPixelRatio(1); shared.renderer.setSize(size, size, false);
    if ((o.costume || null) !== shared.bot.cos) { shared.sc.remove(shared.bot.root); shared.bot = build(T, o); shared.sc.add(shared.bot.root); }
    shared.bot.still = true; shared.bot.set(o); shared.bot.pose(1.15, false); frame(shared.cam, size, size, ang || .62);
    shared.renderer.render(shared.sc, shared.cam);
    const url = shared.renderer.domElement.toDataURL('image/png');
    cache.set(key, url);
    return url;
  }

  window.In4Robot = { COLORS, EMOTIONS: E, COSTUMES, mount, snapshot, needLevel, build,
    /* малює обличчя на canvas: для кнопок вибору емоції та попереднього перегляду */
    face: (c, emo, f, glow) => faceCanvas(c, emo, false, glow, null, f) };
})();
