/* in4 — бібліотека «В розробці»: нові анімовані емоції та костюми.
   Підключати одразу після robot.js. Усе з позначкою wip учні НЕ бачать, доки вчитель не натисне
   «Запустити» в адмінці (Магазин → В розробці): костюм потрапляє в таблицю items, емоція — в emotion_drops.

   Нова емоція: EMO['id'] = { name, lvl, n, fps, still, bg, draw(p, f) } — сітка 32×20, пензель p описано в robot.js (pen).
   Новий костюм: COS['costume-id'] = { name, c, glow, plain, fx, anim, info, extra(k) }.
   У extra можна брати лише ті геометрії three.js, що перелічені в lab/src/engine.js (T), бо робот виходить і в ігри. */
(function () {
  const R = window.In4Robot; if (!R) return;
  const PI = Math.PI, sin = Math.sin, cos = Math.cos;

  /* ==================== ЕМОЦІЇ ==================== */
  const EMO = {};
  const HEART = ['.##.##.', '#######', '#######', '.#####.', '..###..', '...#...'];
  const arc = (p, x, y, w, up, c) => { for (let i = 0; i < w; i++) { const k = (i / (w - 1) - .5) * 2, h = Math.round((1 - Math.pow(Math.abs(k), 2.6)) * w * .28); p.r(x + i, up ? y - h : y + h, 1, 2, c); } };

  EMO.smile = { name: 'Усмішка', lvl: 2, n: 16, fps: 6, note: 'Очі-дужки, іноді моргає', draw(p, f) {
    const b = f === 12; [5, 20].forEach(x => b ? p.r(x, 7, 7, 2) : arc(p, x, 8, 7, true)); arc(p, 10, 13, 12, false); } };
  EMO.xd = { name: 'Ржу', lvl: 3, n: 4, fps: 9, note: 'Трясеться від сміху', draw(p, f) {
    const y = f % 2; [[4, 1], [26, -1]].forEach(([x, d]) => [0, 1, 2, 3, 4, 5, 6].forEach(i => p.r(x + d * (i < 4 ? i : 6 - i) * 2, 3 + i + y, 2, 2)));
    p.r(8, 12 + y, 16, 5); p.r(9, 17 + y, 14, 1); [11, 14, 17, 20].forEach(x => p.r(x, 12 + y, 1, 5, 'k')); p.r(8, 14 + y, 16, 1, 'k'); } };
  EMO.rage = { name: 'Лють', lvl: 4, n: 4, fps: 8, bg: ['#ff3020', '#5c0606'], ink: '#fff1d6', note: 'Екран червоніє, зуби скрегочуть', draw(p, f) {
    const s = f % 2; p.l(5, 4, 12, 8, '#', 2); p.r(8, 8, 4, 2); p.l(25, 4, 18, 8, '#', 2); p.r(20, 8, 4, 2);
    for (let i = 0; i < 12; i++) p.r(10 + i, 14 + ((i + s) % 2), 1, 2); } };
  EMO.spiral = { name: 'Голова обертом', lvl: 4, n: 12, fps: 9, note: 'Спіралі крутяться, рот хвилею', draw(p, f) {
    [8, 23].forEach(cx => { for (let a = 0; a < PI * 4.4; a += .16) { const r = .35 + a * .36; p.s(cx + cos(a - f / 12 * PI * 2) * r, 7 + sin(a - f / 12 * PI * 2) * r); } });
    for (let x = 7; x < 25; x++) p.r(x, 16 + Math.round(sin(x * .9 + f / 12 * PI * 2) * 1.2), 1, 2); } };
  EMO.sob = { name: 'Ридання', lvl: 3, n: 6, fps: 9, note: 'Сльози течуть струмком', draw(p, f) {
    [[4, 1], [20, -1]].forEach(([x]) => { p.r(x, 5, 8, 2); p.r(x + 1, 7, 6, 13, 'b'); for (let y = 7; y < 20; y++) for (let i = 0; i < 6; i++) if ((y - f + i * 2 + 60) % 6 < 2) p.s(x + 1 + i, y, 'w'); });
    arc(p, 13, 16, 6, true); } };
  EMO.meh = { name: 'Без слів', lvl: 2, n: 12, fps: 5, note: 'Каменне обличчя і крапля сорому', draw(p, f) {
    p.r(5, 8, 7, 2); p.r(19, 8, 7, 2); p.r(12, 14, 8, 2); const h = Math.min(5, f); [24, 26, 28].forEach((x, i) => p.r(x, 1, 1, Math.max(0, h - (i % 2)), 'v')); } };
  EMO.kiss = { name: 'Цьомчик', lvl: 5, n: 14, fps: 8, bg: ['#c42be8', '#4a0a78'], ink: '#ffe3f4', note: 'Серця в очах, поцілунок летить', draw(p, f) {
    const b = f % 7 < 2 ? -1 : 0; p.m(HEART, 4, 4 + b); p.m(HEART, 21, 4 + b);
    p.m(['##.', '..#', '##.', '..#', '##.'], 13, 12); if (f > 3) p.m(['#.#', '###', '.#.'], 16 + f * .9, 14 - (f - 3) * .9, 'p'); } };
  EMO.ko = { name: 'Нокаут', lvl: 5, n: 12, fps: 6, bg: ['#2f9e4a', '#08260f'], ink: '#d8ffd0', note: 'Хрестики замість очей, зірочки', draw(p, f) {
    [6, 20].forEach(x => { p.l(x, 5, x + 4, 9, '#', 2); p.l(x + 4, 5, x, 9, '#', 2); });
    p.e(15.5, 16, 4.5, 2.2); p.r(11, 17, 10, 3, ''); for (let i = 0; i < 3; i++) { const a = f / 12 * PI * 2 + i * PI * 2 / 3; p.r(15 + cos(a) * 12, 2 + sin(a) * 1.4, 2, 1, 'y'); } } };
  EMO.shock = { name: 'Шок', lvl: 3, n: 14, fps: 9, still: 6, note: 'Рот розкривається все ширше', draw(p, f) {
    const k = Math.min(1, f / 5); p.e(8, 6.5, 3 + k, 3 + k); p.e(23, 6.5, 3 + k, 3 + k); p.r(8, 5, 2, 2, 'k'); p.r(23, 5, 2, 2, 'k');
    p.e(15.5, 15, 1.5 + k * 1.8, 1.5 + k * 2.6); } };
  EMO.joy = { name: 'Кайф', lvl: 2, n: 8, fps: 7, note: 'Велика усмішка й підстрибування', draw(p, f) {
    const y = [0, 0, -1, -1, 0, 0, 0, 0][f]; p.r(7, 4 + y, 3, 6); p.r(22, 4 + y, 3, 6); p.e(15.5, 12 + y, 6, 6); p.r(8, 5 + y, 16, 7, ''); p.r(7, 4 + y, 3, 6); p.r(22, 4 + y, 3, 6); p.e(15.5, 17 + y, 3, 1.4, 'p'); } };
  EMO.pulse = { name: 'Серцебиття', lvl: 6, n: 32, fps: 14, still: 24, note: 'Кардіограма біжить екраном', draw(p, f) {
    const W = [0, 0, 0, 0, 0, 0, 0, -1, -1, 0, 0, 1, -5, -7, 6, 3, 0, 0, -2, -2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
    let prev = 10; for (let x = 0; x < 32; x++) { const y = 10 + W[x], age = (f - x + 32) % 32, c = age < 22 ? (age < 2 ? 'w' : '#') : 'd'; p.l(x, prev, x, y, c); prev = y; }
    if (f > 11 && f < 18) p.m(['#.#', '###', '.#.'], 27, 1, 'p'); else p.m(['...', '.#.', '...'], 27, 1, 'p'); } };
  EMO.battery = { name: 'Зарядка', lvl: 4, n: 10, fps: 3, still: 6, note: 'Батарея заповнюється', draw(p, f) {
    p.r(5, 7, 20, 11); p.r(6, 8, 18, 9, ''); p.r(25, 10, 2, 5); const n = Math.min(4, Math.floor(f / 2)), c = n < 2 ? 'r' : n < 3 ? 'y' : 'g';
    for (let i = 0; i < n; i++) p.r(7 + i * 4, 9, 3, 7, c); if (f % 2 === 0 || f > 7) p.m(['..##', '.##.', '####', '..#.', '.#..'], 14, 1, 'y'); } };
  /* — понад референси — */
  EMO.shy = { name: 'Соромʼязливий', lvl: 3, n: 24, fps: 6, note: 'Відводить очі й червоніє', draw(p, f) {
    const d = f < 9 ? -1 : f < 12 ? 0 : f < 21 ? 2 : 0; [6, 20].forEach(x => { p.e(x + 2.5, 8, 3.2, 3.4); p.r(x + 2 + d, 9, 2, 2, 'k'); p.r(x - 1, 4, 8, 2, ''); });
    [2, 25].forEach(x => { p.r(x, 13, 2, 1, 'p'); p.r(x + 2, 14, 2, 1, 'p'); p.r(x + 4, 13, 1, 1, 'p'); }); p.r(14, 15, 2, 1); p.r(16, 16, 2, 1); } };
  EMO.sus = { name: 'Підозра', lvl: 5, n: 20, fps: 6, note: 'Примружені очі бігають туди-сюди', draw(p, f) {
    const d = f < 8 ? -2 : f < 10 ? 0 : f < 18 ? 2 : 0; [4, 19].forEach(x => { p.r(x, 7, 9, 4); p.r(x + 3 + d, 7, 3, 4, 'k'); }); p.l(4, 4, 12, 5, '#'); p.r(19, 3, 9, 1); p.r(12, 16, 7, 1); p.r(18, 15, 2, 1); } };
  EMO.fire = { name: 'У вогні', lvl: 7, n: 8, fps: 10, note: 'Полумʼя в очах', draw(p, f) {
    [8, 23].forEach((cx, q) => { for (let y = 0; y < 13; y++) { const k = y / 12, w = sin(Math.pow(k, .75) * PI * .86) * 4.6 * (.85 + .15 * sin(f * 1.6 + q)), o = sin(y * .8 + f / 8 * PI * 2) * (1 - k) * 1.6;
      for (let x = -5; x <= 5; x++) { const r = Math.abs(x); if (r <= w) p.s(cx + x + o, 1 + y, r < w * .35 && k > .5 ? 'w' : r < w * .7 && k > .3 ? 'y' : 'o'); } } });
    p.r(11, 17, 10, 2, 'o'); p.r(20, 16, 2, 1, 'o'); } };
  const PATH = []; for (let i = 0; i < 72; i++) { const a = i / 72 * PI * 2; PATH.push([15.5 + cos(a) * 12.5, 10 + sin(a * 2) * 6.5]); }
  EMO.python = { name: 'Пітончик', lvl: 8, n: 72, fps: 14, still: 60, note: 'Змійка повзе екраном і не може спіймати яблуко', draw(p, f) {
    for (let i = 26; i >= 0; i--) { const [x, y] = PATH[(f - i + 72) % 72]; p.r(x - .5, y - .5, 2, 2, i % 6 < 3 ? 'y' : 'b'); }
    const [x, y] = PATH[f], [ax, ay] = PATH[(f + 12) % 72]; p.r(x - 1, y - 1, 3, 3, 'b'); p.s(x, y, 'w'); p.r(ax - .5, ay - .5, 2, 2, 'r'); p.s(ax, ay - 2, 'g'); } };
  EMO.load = { name: 'Думаю…', lvl: 4, n: 16, fps: 9, still: 10, note: 'Завантаження думки', draw(p, f) {
    for (let i = 0; i < 8; i++) { const a = i / 8 * PI * 2, k = (f - i * 2 + 16) % 16; p.r(15 + cos(a) * 5, 6 + sin(a) * 4.6, 2, 2, k < 4 ? 'w' : k < 9 ? '#' : 'd'); }
    p.r(5, 15, 22, 4); p.r(6, 16, 20, 2, ''); p.r(6, 16, Math.round(f / 15 * 20), 2, 'g'); } };
  EMO.gg = { name: 'GG', lvl: 6, n: 8, fps: 5, note: 'Перемога! Літери й конфеті', draw(p, f) {
    const G = ['.#####.', '##...##', '##.....', '##.####', '##...##', '##...##', '.#####.']; p.m(G, 7, 7 + (f % 4 < 2 ? 0 : -1), 'y'); p.m(G, 18, 7 + (f % 4 < 2 ? -1 : 0), 'y');
    [[2, 'p'], [6, 'g'], [11, '#'], [16, 'o'], [21, 'p'], [26, 'g'], [29, '#']].forEach(([x, c], i) => p.s(x, (i * 7 + f * 2.5) % 20, c)); } };

  Object.keys(EMO).forEach(id => { R.EMOTIONS[id] = Object.assign({ wip: true }, EMO[id]); });

  /* ==================== КОСТЮМИ: помічники ==================== */
  /* наліпка або напис: canvas → площина. ry — поворот навколо Y (PI/2 — правий бік) */
  function decal(k, w, h, res, draw, x, y, z, ry, par, glow) {
    const c = document.createElement('canvas'); c.width = Math.round(w * res); c.height = Math.round(h * res);
    const g = c.getContext('2d'); draw(g, c.width, c.height);
    const tx = new k.T.CanvasTexture(c); tx.minFilter = k.T.LinearFilter; tx.colorSpace = 'srgb'; tx.anisotropy = 4;
    const m = glow ? new k.T.MeshBasicMaterial({ map: tx, transparent: true, depthWrite: false }) : new k.T.MeshStandardMaterial({ map: tx, transparent: true, roughness: .6, depthWrite: false });
    const p = new k.T.Mesh(new k.T.PlaneGeometry(w, h), m); p.position.set(x, y, z); p.rotation.y = ry || 0; (par || k.rig).add(p); return p;
  }
  const JP = '"Hiragino Sans","Yu Gothic UI","Noto Sans CJK JP","Noto Sans JP",Manrope,sans-serif';
  function txt(g, s, x, y, size, color, o) {
    o = o || {}; g.save(); g.translate(x, y); if (o.r) g.rotate(o.r); g.font = `${o.i ? 'italic ' : ''}900 ${size}px ${o.f || JP}`; g.textAlign = 'center'; g.textBaseline = 'middle';
    if (o.st) { g.lineWidth = o.sw || size * .22; g.lineJoin = 'round'; g.strokeStyle = o.st; g.strokeText(s, 0, 0, o.max); } g.fillStyle = color; g.fillText(s, 0, 0, o.max); g.restore();
  }
  const rr = (g, x, y, w, h, r) => { g.beginPath(); g.moveTo(x + r, y); g.arcTo(x + w, y, x + w, y + h, r); g.arcTo(x + w, y + h, x, y + h, r); g.arcTo(x, y + h, x, y, r); g.arcTo(x, y, x + w, y, r); g.closePath(); };
  const glowM = (k, c) => new k.T.MeshBasicMaterial({ color: c });
  const metal = (k, c, r) => new k.T.MeshStandardMaterial({ color: c || '#aeb6c4', metalness: .55, roughness: r || .35, flatShading: true });
  function mesh(k, geo, mat, x, y, z, par) { const m = new k.T.Mesh(geo, mat); m.position.set(x, y, z); m.castShadow = true; (par || k.rig).add(m); return m; }
  const cyl = (k, r, h, mat, x, y, z, par, axis, r2) => { const m = mesh(k, new k.T.CylinderGeometry(r2 == null ? r : r2, r, h, 20), mat, x, y, z, par); if (axis === 'x') m.rotation.z = PI / 2; if (axis === 'z') m.rotation.x = PI / 2; return m; };
  const grp = (k, x, y, z, par) => { const g = new k.T.Group(); g.position.set(x, y, z); (par || k.rig).add(g); return g; };
  const rot = (m, x, y, z) => { m.rotation.set(x || 0, y || 0, z || 0); return m; };

  const COS = {};

  /* ---------- 1. Кіберпанк ---------- */
  COS['costume-cyber'] = { name: 'Кіберпанк 2099', c: ['#ffd60a', '#17181c', '#17181c'], glow: '#19f0ff', phones: false, plain: true, fx: 'epic', fxc: '#19f0ff',
    info: { description: 'Зібраний зі шматків: неон, болти, дроти й японські наліпки', price: 420, level: 4, rarity: 'epic', emotion: 'normal' },
    anim(t, { rig, head, arms }) {
      const gl = (t % 3.4) < .22 ? sin(t * 90) : 0; head.rotation.z = sin(t * 1.1) * .04 + gl * .07; head.position.x = gl * .22;
      arms[0].rotation.x = sin(t * 2) * .1; arms[1].rotation.x = -.35 + sin(t * 1.4) * .22; arms[1].rotation.z = .08; rig.position.y = Math.abs(sin(t * 2)) * .3;
    },
    extra(k) {
      const blk = k.m('#17181c'), dk = k.m('#2c2f37'), st = metal(k), or = k.m('#ff6a13'), wh = k.m('#e9ecf2'), cy = glowM(k, '#19f0ff'), mg = glowM(k, '#ff2e88'), H = k.head;
      const bolt = (x, y, z, par, ax) => cyl(k, .32, .3, st, x, y, z, par, ax);
      // голова: різнорідні панелі на стібках
      k.box(5.2, .5, 9.3, blk, 3, 8.9, 0, H); k.box(4.2, .55, 5, wh, -3.1, 8.9, -1.6, H);
      for (let i = 0; i < 5; i++) k.box(1.5, .2, .35, st, .3, 9.42, -3.6 + i * 1.7, H);
      bolt(-4.6, 9.6, .4, H); bolt(-1.6, 9.6, .4, H); bolt(-4.6, 9.6, -3.6, H);
      k.box(.5, 4.6, 8.4, blk, 5.55, 0, -.2, H); k.box(.45, 3.6, 4, or, -5.6, 4.8, -2, H); k.box(.5, 4.2, 5.4, dk, -5.6, .3, .8, H);
      k.box(11.3, .8, .5, blk, 0, 8.25, 4.5, H);
      // попереджувальна смуга під екраном
      decal(k, 9.4, .8, 40, (g, w, h) => { g.fillStyle = '#ffd60a'; g.fillRect(0, 0, w, h); g.fillStyle = '#17181c'; for (let x = -h; x < w; x += h * 1.5) { g.beginPath(); g.moveTo(x, h); g.lineTo(x + h, 0); g.lineTo(x + h * 1.75, 0); g.lineTo(x + h * .75, h); g.fill(); } }, 0, .42, 4.56, 0, H);
      // неонові трубки
      const n1 = k.box(.3, 7.4, .3, cy, 5.05, .9, 4.6, H), n2 = k.box(.3, 7.4, .3, mg, -5.05, .9, 4.6, H);
      // додатковий обʼєктив
      const eye = grp(k, -4.1, 8.9, 4.7, H); cyl(k, 1.15, 1.6, blk, 0, 0, 0, eye, 'z'); cyl(k, .85, .3, st, 0, 0, .8, eye, 'z'); const lens = cyl(k, .55, .3, new k.T.MeshBasicMaterial({ color: '#ff2e88' }), 0, 0, .95, eye, 'z');
      // вуха-модулі, антени, дріт
      cyl(k, 1.7, .9, dk, 6, 4.9, -1, H, 'x'); cyl(k, 1.15, .4, cy, 6.4, 4.9, -1, H, 'x'); cyl(k, .7, .5, blk, 6.45, 4.9, -1, H, 'x');
      cyl(k, 1.4, .9, st, -6.1, 3, -1.4, H, 'x');
      k.box(.35, 4.4, .35, st, 4.6, 9, -3, H); const tip = k.box(.7, .7, .7, mg, 4.6, 13.2, -3, H); k.box(.3, 2.6, .3, blk, 3.4, 9, -3.2, H);
      [['#ff2e88', 0], ['#19f0ff', .5], ['#17181c', -.55]].forEach(([c, o], i) => { const w = mesh(k, new k.T.TorusGeometry(2.4 + i * .25, .2, 8, 20, PI), k.m(c), -5.6, .6 + o * .4, -1.4 + o, H); w.rotation.set(0, PI / 2, PI); });
      // наліпки
      const S = [
        (g, w, h) => { rr(g, 4, 4, w - 8, h - 8, 14); g.fillStyle = '#ff2e88'; g.fill(); g.lineWidth = 6; g.strokeStyle = '#fff'; g.stroke(); txt(g, 'ロボ', w / 2, h * .42, h * .42, '#fff'); txt(g, 'ROBO·CLUB', w / 2, h * .79, h * .16, '#17181c', { max: w * .8 }); },
        (g, w, h) => { g.beginPath(); g.arc(w / 2, h / 2, w / 2 - 5, 0, 7); g.fillStyle = '#fff'; g.fill(); g.beginPath(); g.arc(w / 2, h / 2, w / 2 - 12, 0, 7); g.fillStyle = '#e8322b'; g.fill(); txt(g, '電', w / 2, h / 2, h * .56, '#fff'); },
        (g, w, h) => { g.fillStyle = '#17181c'; g.fillRect(0, 0, w, h); g.fillStyle = '#19f0ff'; g.fillRect(0, 0, w, 7); txt(g, '危険', w / 2, h * .36, h * .34, '#ffd60a'); txt(g, 'DANGER', w / 2, h * .72, h * .2, '#fff', { max: w * .84 }); },
        (g, w, h) => { txt(g, '404', w / 2, h / 2, h * .8, '#19f0ff', { i: 1, st: '#17181c', f: 'Manrope,sans-serif', max: w * .9 }); },
        (g, w, h) => { txt(g, 'in4', w / 2, h / 2, h * .8, '#ffd60a', { st: '#ff2e88', f: 'Manrope,sans-serif', max: w * .86 }); }
      ];
      decal(k, 3.5, 2.5, 60, S[0], 5.83, 2.4, 1.8, PI / 2, H).rotation.x = 0; decal(k, 2.1, 2.1, 70, S[1], 5.54, 7.4, 2.7, PI / 2, H); decal(k, 2.6, 2, 70, S[2], 5.83, 2, -2.6, PI / 2, H); decal(k, 2.6, 1.3, 70, S[3], 5.54, 7.9, -.2, PI / 2, H);
      decal(k, 3.2, 1.6, 70, S[4], -5.88, 2.4, .8, -PI / 2, H); decal(k, 2, 2, 70, S[1], -5.86, 6.6, -2, -PI / 2, H);
      const top = decal(k, 3, 2.2, 60, S[0], 3, 9.43, 1.6, 0, H); top.rotation.set(-PI / 2, 0, .2);
      // тулуб: реактор, латки, ремінь
      k.box(8.3, 1, 6.3, blk, 0, 4.1, 0); k.box(3.4, 3.8, .4, blk, -2, 5.3, 2.95); k.box(3.2, 1.6, .45, or, 2.2, 7.3, 2.95); k.box(3.2, 1.7, .4, wh, 2.2, 5.3, 2.95);
      for (let i = 0; i < 4; i++) k.box(.25, .9, .2, st, .9 + i * .85, 6.75, 3.2);
      cyl(k, 1.35, .5, st, -2, 7.2, 3.2, null, 'z'); const core = cyl(k, .95, .3, cy, -2, 7.2, 3.42, null, 'z'); cyl(k, .4, .4, blk, -2, 7.2, 3.45, null, 'z');
      decal(k, 2.8, 1.2, 70, (g, w, h) => { g.fillStyle = '#17181c'; let x = 6, i = 0; while (x < w - 8) { const b = 3 + (i * 7 % 5) * 2; g.fillRect(x, 8, b, h * .55); x += b + 5; i++; } txt(g, 'IN4-2099', w / 2, h * .82, h * .26, '#17181c', { f: 'monospace' }); }, 2.2, 6.15, 3.17);
      k.box(1.6, 1, .5, st, 0, 4.1, 3.1);
      // ранець із батареями
      k.box(6, 4.6, 1.6, dk, 0, 4.7, -3.7); [-1.6, 1.6].forEach((x, i) => { cyl(k, .85, 4.2, st, x, 7, -4.8); cyl(k, .9, .6, i ? mg : cy, x, 7.6, -4.8); });
      // ліва рука — з неоновим кільцем, права — «чужий» промисловий маніпулятор
      const [a0, a1] = k.arms; k.box(2.1, .4, 2.5, cy, 0, -2.4, 0, a0); k.box(2.2, 1.2, 2.6, blk, 0, -1, 0, a0);
      k.box(2.7, 1.8, 3, or, .3, -1.3, 0, a1); bolt(1.75, -.4, .8, a1, 'x'); bolt(1.75, -.4, -.8, a1, 'x'); k.box(2.3, 1.6, 2.7, st, .3, -4, 0, a1); cyl(k, .25, 2, st, 1.2, -2, .9, a1); cyl(k, .25, 2, st, 1.2, -2, -.9, a1);
      k.box(.5, 1.5, .8, blk, -.4, -6.3, .7, a1); k.box(.5, 1.5, .8, blk, .9, -6.3, .7, a1); k.box(.5, 1.3, .8, blk, .3, -6.1, -.8, a1);
      k.mats.sole.color.set('#19f0ff'); k.mats.sole.emissive.set('#0a8fa0'); [-1.9, 1.9].forEach(x => k.box(3.1, .5, 1.4, k.m('#ffd60a'), x, 1.6, 1.6));
      k.tick(t => { const f = sin(t * 23) > .93 ? .25 : 1; n2.material.color.setRGB(1 * f, .18 * f, .53 * f); const b = .75 + sin(t * 3) * .25; lens.scale.setScalar(.8 + b * .3); core.scale.set(b + .25, 1, b + .25); tip.visible = (t * 1.6 % 1) < .6; n1.scale.y = 1; });
    } };

  /* ---------- 2. Ретро-консоль ---------- */
  COS['costume-console'] = { name: 'Ретро-консоль', c: ['#8fe0c8', '#22305c', '#ff6b57'], glow: '#d8ff7a', phones: false, plain: true, fx: 'rare', fxc: '#d8ff7a',
    info: { description: 'Кишенькова консоль in4 PLAY: хрестовина, кнопки й картридж', price: 320, level: 3, rarity: 'rare', emotion: 'gg' },
    anim(t, { rig, head, arms }) { const b = Math.floor(t * 4) % 4; arms[0].rotation.x = b === 0 ? -.45 : -.1; arms[1].rotation.x = b === 2 ? -.45 : -.1; arms[0].rotation.z = -.2; arms[1].rotation.z = .2; head.rotation.z = sin(t * 4 * PI / 2) * .05; rig.position.y = Math.abs(sin(t * PI)) * .35; },
    extra(k) {
      const nv = k.m('#22305c'), sh = k.m('#76cdb4'), co = k.m('#ff6b57'), ye = k.m('#ffd23f'), cr = k.m('#fff6df'), H = k.head;
      // корпус: рамка дисплея і грані
      k.box(10.2, .75, .5, nv, 0, 8.1, 4.4, H); k.box(10.2, .75, .5, nv, 0, .15, 4.4, H); [-1, 1].forEach(s => k.box(.75, 8, .5, nv, s * 4.75, .5, 4.4, H));
      const led = k.box(.45, .45, .3, new k.T.MeshBasicMaterial({ color: '#ff4632' }), -4.7, 5.6, 4.6, H);
      decal(k, 5, .62, 70, (g, w, h) => { txt(g, 'in4 PLAY · 8 KB', w / 2, h / 2, h * .78, '#d8ff7a', { f: 'Manrope,sans-serif', max: w }); }, 0, .52, 4.68, 0, H);
      [2.4, 6.2].forEach(y => k.box(11.25, .3, 9.02, sh, 0, y, 0, H));
      // картридж стирчить згори
      k.box(8, 1, 3.4, nv, 0, 8.7, -1.7, H); const cart = grp(k, 0, 9.2, -1.7, H); k.box(6.8, 4.2, 1.9, cr, 0, 0, 0, cart); k.box(5, .5, 2, nv, 0, 3.4, 0, cart);
      const lab = (g, w, h) => { g.fillStyle = '#3a5ff0'; g.fillRect(0, 0, w, h); g.fillStyle = '#ffd23f'; g.beginPath(); g.arc(w * .82, h * .32, h * .22, 0, 7); g.fill(); g.fillStyle = '#ff6b57'; g.beginPath(); g.moveTo(0, h); g.lineTo(w * .3, h * .55); g.lineTo(w * .55, h * .8); g.lineTo(w * .8, h * .6); g.lineTo(w, h); g.fill(); txt(g, 'PYTHON', w * .42, h * .32, h * .34, '#fff', { st: '#22305c', f: 'Manrope,sans-serif', max: w * .7 }); };
      decal(k, 5.6, 2.5, 60, lab, 0, 1.75, .97, 0, cart); decal(k, 5.6, 2.5, 60, lab, 0, 1.75, -.97, PI, cart);
      // логотип збоку
      const logo = (g, w, h) => { rr(g, 5, 5, w - 10, h - 10, h * .28); g.fillStyle = '#22305c'; g.fill(); txt(g, 'in4', w * .31, h * .5, h * .56, '#fff', { f: 'Manrope,sans-serif', max: w * .42 }); rr(g, w * .52, h * .22, w * .4, h * .56, h * .16); g.fillStyle = '#ff6b57'; g.fill(); txt(g, 'PLAY', w * .72, h * .52, h * .34, '#fff', { f: 'Manrope,sans-serif', max: w * .34 }); };
      [1, -1].forEach(s => { decal(k, 6.6, 2.2, 60, logo, s * 5.66, 4.6, 0, s * PI / 2, H); for (let i = 0; i < 4; i++) k.box(.2, .9, .35, nv, s * 5.58, 1, -2.2 + i * .9, H); });
      cyl(k, 1, .5, nv, 5.7, 7.9, -2.8, H, 'x'); // коліщатко гучності
      // передня панель
      k.box(8.9, 5.5, 6.7, 'hoodie', 0, 4, 0); k.box(9, .35, 6.8, sh, 0, 8.9, 0);
      const F = 3.4; k.box(2.7, .9, .6, nv, -2.3, 6.4, F); k.box(.9, 2.7, .6, nv, -2.3, 5.5, F); k.box(.6, .6, .7, k.m('#3a4c86'), -2.3, 6.55, F);
      const A = cyl(k, .85, .7, co, 3.1, 7.6, F + .1, null, 'z'), B = cyl(k, .85, .7, ye, 1.4, 6.5, F + .1, null, 'z');
      [[3.1, 7.6, 'A'], [1.4, 6.5, 'B']].forEach(([x, y, s]) => decal(k, 1, 1, 60, (g, w, h) => txt(g, s, w / 2, h / 2, h * .8, '#22305c', { f: 'Manrope,sans-serif' }), x, y, F + .48));
      [-.9, .5].forEach(x => rot(k.box(1.1, .35, .3, nv, x, 4.55, F), 0, 0, .35)); for (let i = 0; i < 4; i++) rot(k.box(.22, 1.1, .2, nv, 2.1 + i * .55, 4.3, F), 0, 0, -.4);
      k.arms.forEach(a => { k.box(2, .7, 2.4, nv, 0, -3.5, 0, a); k.box(2, .5, 2.4, ye, 0, -.9, 0, a); });
      k.tick(t => { const b = Math.floor(t * 4) % 4; A.position.z = F + (b === 2 ? -.1 : .1); B.position.z = F + (b === 0 ? -.1 : .1); led.material.color.set(sin(t * 4) > -.4 ? '#ff4632' : '#6b1a12'); cart.position.y = 9.2 + Math.max(0, sin(t * 1.3)) * .25; });
    } };

  /* ---------- 3. Динозавр ---------- */
  COS['costume-dino'] = { name: 'Динозаврик Р-р-р', c: ['#58b947', '#c9ec8f', '#58b947'], glow: '#ffe27a', phones: false, plain: true, fx: 'rare', fxc: '#a8f06a',
    info: { description: 'Обличчя визирає з пащі, а довгий хвіст живе своїм життям', price: 340, level: 3, rarity: 'rare', emotion: 'joy' },
    anim(t, { rig, head, arms }) { const s = sin(t * 3.2); rig.rotation.z = s * .07; rig.position.y = Math.abs(s) * .5; head.rotation.z = -s * .05; head.rotation.x = Math.max(0, sin(t * .9)) * -.08; arms[0].rotation.x = -1.15 + sin(t * 6.4) * .16; arms[1].rotation.x = -1.15 - sin(t * 6.4) * .16; arms[0].rotation.z = .12; arms[1].rotation.z = -.12; },
    extra(k) {
      const g1 = 'hoodie', dg = k.m('#3c9433'), be = k.m('#d9f2a5'), wh = k.m('#fffdf2'), or = k.m('#ff9a3c'), blk = k.m('#15161a'), H = k.head;
      const cone = (r, h, m, x, y, z, par, rx, rz) => rot(mesh(k, new k.T.ConeGeometry(r, h, 4), m, x, y, z, par), rx, 0, rz);
      // верхня щелепа-капюшон
      k.box(11.4, 2.6, 9, g1, 0, 8.3, -.2, H); k.box(10.4, 2.2, 3.6, g1, 0, 8.4, 5.4, H); k.box(8.8, 1, 3, dg, 0, 10.4, 4.6, H); k.box(11.6, 1, 6, dg, 0, 10.5, -1.4, H);
      [-1, 1].forEach(s => { k.box(.9, .7, .4, blk, s * 2, 9.5, 7.1, H); k.box(1, 8.6, 3, g1, s * 5.5, -.2, 4, H); });
      for (let i = 0; i < 6; i++) cone(.62, 1.3, wh, -4.2 + i * 1.68, 7.85, 6.7, H, PI); [-1, 1].forEach(s => [3.4, 5].forEach(z => cone(.55, 1.1, wh, s * 4.8, 7.9, z, H, PI)));
      // очі на маківці
      [-1, 1].forEach(s => { k.box(3, 2.8, 2.6, g1, s * 3, 10.6, 2, H); k.box(2.2, 1.9, .3, wh, s * 3, 11.1, 3.3, H); k.box(.95, 1.3, .3, blk, s * 2.7, 11.1, 3.5, H); k.box(.4, .4, .3, wh, s * 2.7 + .2, 11.9, 3.65, H); rot(k.box(2.8, .7, .8, dg, s * 3, 12.7, 3.2, H), 0, 0, s * .18); });
      // нижня щелепа
      k.box(10.6, 1.6, 4.4, g1, 0, -1.2, 4.2, H); k.box(9.4, .5, 4, k.m('#ff8f9c'), 0, .2, 4.2, H); for (let i = 0; i < 5; i++) cone(.5, 1, wh, -3.8 + i * 1.9, .85, 6, H);
      // животик
      k.box(5.6, 4.6, .5, be, 0, 4.4, 3); [5.3, 6.5, 7.7].forEach(y => k.box(5.7, .25, .55, k.m('#b5dc7a'), 0, y, 3));
      // гребінь
      [[10.8, 1.4, 1.1], [11.4, -1.4, 1.4], [10.6, -4, 1.2]].forEach(([y, z, r]) => cone(r, 2.6 * r, or, 0, y + 1.4, z, H)); [[6.2, -5], [2.6, -5]].forEach(([y, z]) => cone(1, 2.2, or, 0, y, z, H, -PI / 2)); cone(.9, 2, or, 0, 7, -3.8, null, -PI / 2);
      // плями
      [[5.62, 5.8, -1.5, 1.7], [5.62, 3.4, 1, 1.1], [5.62, 2, -2.6, 1.3], [-5.62, 5, -.8, 1.7], [-5.62, 2.4, -2.4, 1.2]].forEach(([x, y, z, s]) => k.box(.2, s, s, dg, x, y, z, H));
      // хвіст: ланцюжок ланок, загнутий праворуч
      const seg = []; let par = grp(k, 0, 5.6, -2.6); const base = par;
      for (let i = 0; i < 8; i++) { const w = 5 - i * .55; k.box(w, w * .86, 2.05, g1, 0, -w * .43, -1.1, par); if (i < 7) cone(.75 - i * .06, 1.7 - i * .12, or, 0, w * .43 + .6, -1.1, par); if (i < 6) k.box(w * .7, .2, 2.2, be, 0, -w * .43 - .1, -1.1, par); seg.push(par); par = grp(k, 0, 0, -1.7, par); }
      base.rotation.x = -.34;
      // кігті
      [-1.9, 1.9].forEach(x => [-1, 0, 1].forEach(i => k.box(.6, .7, .8, wh, x + i * .95, .3, 2.6))); k.arms.forEach(a => [-.5, .5].forEach(x => k.box(.45, .8, .5, wh, x, -5.5, .5, a)));
      k.mats.sole.color.set('#3c9433');
      k.tick(t => { seg.forEach((s, i) => { if (!i) { s.rotation.y = -.3 + sin(t * 2.4) * .12; return; } s.rotation.y = -.17 + sin(t * 2.4 - i * .55) * .12; s.rotation.x = i < 3 ? .1 : .13; }); });
    } };

  /* ---------- 4. Синочка-корзиночка ---------- */
  COS['costume-baby'] = { name: 'Синочка-корзиночка', c: ['#ffe2cc', '#7db7f0', '#ffffff'], glow: '#ffb3c9', phones: false, plain: true, fx: 'rare', fxc: '#ff9cc0',
    info: { description: 'Зализане волосся, комбінезончик і корзиночка від мами', price: 260, level: 2, rarity: 'rare', emotion: 'shy' },
    anim(t, { rig, head, arms }) { rig.rotation.y = sin(t * 1.2) * .2; rig.rotation.z = sin(t * 1.2) * .03; head.rotation.z = .1 + sin(t * 1.2) * .06; head.rotation.x = .1; arms[0].rotation.x = -.55 + sin(t * 2.4) * .06; arms[0].rotation.z = .42; arms[1].rotation.x = -.95; arms[1].rotation.z = .16; rig.position.y = 0; },
    extra(k) {
      const hair = new k.T.MeshStandardMaterial({ color: '#4a2c1c', roughness: .25, flatShading: true }), shine = k.m('#8a5a3c'), bl = k.m('#7db7f0'), db = k.m('#5a97d6'), wh = k.m('#ffffff'), red = k.m('#e8443a'), ye = k.m('#ffd23f'), H = k.head;
      // зализане волосся з проділом збоку
      k.box(11.7, 1.5, 9.8, hair, 0, 8.5, -.1, H); k.box(7.2, .9, 9.2, hair, 1.9, 9.8, -.2, H); k.box(2.6, .5, 9, hair, -4, 9.8, -.2, H); k.box(11.7, 5.6, 1, hair, 0, 3.4, -4.7, H);
      [-1, 1].forEach(s => { k.box(.8, 3.6, 7, hair, s * 5.65, 5.2, -1.1, H); k.box(.75, 1.6, 1.2, hair, s * 5.65, 3.8, 2, H); });
      [-.6, 1.3, 3.2].forEach(x => rot(k.box(.32, .12, 7.8, shine, x + .6, 10.66, -.2, H), 0, .07, 0)); rot(k.box(6.6, 1.1, .9, hair, 1.7, 8, 4.6, H), 0, 0, -.1);
      const curl = mesh(k, new k.T.TorusGeometry(.95, .34, 8, 20, PI * 1.6), hair, -2.3, 7.7, 5.2, H); curl.rotation.z = 1;
      // вушка й щічки
      [-1, 1].forEach(s => { k.box(.9, 2.2, 1.6, 'hoodie', s * 5.9, 2.4, .4, H); k.box(1.7, .85, .15, k.m('#ff9db5'), s * 3.7, .95, 4.62, H); });
      // білий комірець і метелик
      k.box(9, .6, 6.8, wh, 0, 8.8, 0); [-1, 1].forEach(s => rot(k.box(3.4, 1.5, .5, wh, s * 1.9, 7.7, 3.3), 0, 0, s * .22));
      const bow = grp(k, 0, 7.9, 3.8); k.box(.8, .9, .7, red, 0, -.45, 0, bow); [-1, 1].forEach(s => { k.box(1.3, 1.5, .5, red, s * 1.05, -.75, 0, bow); k.box(.5, 1.9, .5, red, s * 1.8, -.95, 0, bow); });
      // сорочечка й комбінезон
      k.box(8.15, 5.3, 6.15, wh, 0, 4.2, 0); k.arms.forEach(a => { k.box(2.3, 2, 2.7, wh, 0, -1.9, 0, a); k.box(2.4, .5, 2.8, db, 0, -2.1, 0, a); });
      k.box(8.5, 2.6, 6.5, bl, 0, 3.9, 0); k.box(5.2, 2, .5, bl, 0, 5.9, 3.1); [-1.9, 1.9].forEach(x => { k.box(3.3, 1.7, 3.3, bl, x, 2.7, 0); k.box(3.45, .45, 3.45, db, x, 2.6, 0); k.box(2.6, 1, 2.6, wh, x, 1.8, 0); k.box(.9, 3.2, 6.6, bl, x * 1.25, 6.2, 0); k.box(.7, .7, .3, ye, x * 1.15, 6.9, 3.35); });
      decal(k, 2.6, 1.7, 70, (g, w, h) => { rr(g, 4, 4, w - 8, h - 8, 20); g.fillStyle = '#fff7e8'; g.fill(); g.setLineDash([9, 7]); g.lineWidth = 4; g.strokeStyle = '#e8443a'; g.stroke(); txt(g, 'мамин', w / 2, h * .36, h * .27, '#3b4a6b', { f: 'Manrope,sans-serif' }); txt(g, '♥', w / 2, h * .7, h * .36, '#e8443a', { f: 'sans-serif' }); }, 0, 6.35, 3.39);
      // корзиночка
      const b = grp(k, .5, -4.6, .2, k.arms[1]), w1 = k.m('#d79a4e'), w2 = k.m('#b87a34'); mesh(k, new k.T.TorusGeometry(1.9, .22, 8, 20, PI), w2, 0, -1.7, 0, b);
      for (let i = 0; i < 4; i++) k.box(3.9 - (3 - i) * .2, .62, 3 - (3 - i) * .2, i % 2 ? w1 : w2, 0, -4 + i * .6, 0, b); k.box(4.2, .4, 3.3, w2, 0, -1.7, 0, b);
      k.box(3.4, .3, 2.6, wh, 0, -1.4, 0, b); k.box(1.4, .9, .15, red, .3, -2.4, 1.72, b); [[-.9, .3], [.8, -.3], [.1, .7]].forEach(([x, z], i) => { cyl(k, .6, .6, k.m('#f2b866'), x, -.9, z, b); mesh(k, new k.T.SphereGeometry(.6, 12, 8), k.m(['#ff8fb4', '#fff3d6', '#b98cff'][i]), x, -.5, z, b); });
      k.tick(t => { b.scale.setScalar(.85); b.rotation.x = .95 + sin(t * 2.4) * .06; b.rotation.z = -.1 + sin(t * 1.2) * .08; bow.rotation.z = sin(t * 2) * .05; });
    } };

  /* ---------- 5. Оні-ронін ---------- */
  COS['costume-oni'] = { name: 'Оні-ронін', c: ['#23262e', '#c92a2a', '#15161a'], glow: '#b9ff4a', phones: false, plain: true, fx: 'epic', fxc: '#b9ff4a',
    info: { description: 'Роги демона, катана за спиною і сюрикени на орбіті', price: 440, level: 5, rarity: 'epic', emotion: 'rage' },
    anim(t, { rig, head, arms }) { rig.position.y = .1 + sin(t * 1.6) * .12; head.rotation.z = sin(t * .8) * .04; rig.rotation.y = sin(t * .7) * .1; arms[0].rotation.x = -.5; arms[0].rotation.z = .3; arms[1].rotation.x = -.2 + sin(t * 1.6) * .06; arms[1].rotation.z = .12; },
    extra(k) {
      const blk = k.m('#15161a'), red = k.m('#c92a2a'), horn = k.m('#ff4a3a', '#5a0800'), st = metal(k, '#c3cad6', .25), gold = k.m('#d9a441'), wh = k.m('#f4efe2'), li = glowM(k, '#b9ff4a'), H = k.head;
      // роги з ланок
      [-1, 1].forEach(s => { let g = grp(k, s * 3.5, 8.8, 2.4, H); cyl(k, 1.5, .8, gold, 0, .1, 0, g); g.rotation.z = -s * .5; for (let i = 0; i < 5; i++) { cyl(k, 1.15 - i * .22, 1.2, i % 2 ? red : horn, 0, .9, 0, g, null, .93 - i * .22); const n = grp(k, 0, 1.05, 0, g); n.rotation.z = s * .24; g = n; } });
      // шолом і маска
      k.box(11.6, 1.1, 9.8, blk, 0, 8.1, 0, H); k.box(9, 1, 7.4, blk, 0, 9.1, -.4, H); k.box(1.4, .5, 7.6, gold, 0, 10, -.4, H); k.box(11.7, .35, 9.9, li, 0, 7.85, 0, H);
      [-1, 1].forEach(s => { [0, 1, 2].forEach(i => rot(k.box(.6, 2, 7 - i * .6, i % 2 ? red : blk, s * (5.8 + i * .35), 5.4 - i * 1.9, -1, H), 0, 0, s * .16)); });
      k.box(10, 2, 1.3, red, 0, -.9, 4.4, H); k.box(6, .5, .3, blk, 0, .1, 5.05, H); [-3.4, 3.4].forEach(x => mesh(k, new k.T.ConeGeometry(.55, 2, 6), wh, x, 1.4, 5.1, H)); [-1.6, 0, 1.6].forEach(x => k.box(.3, .7, .3, gold, x, -.7, 5.05, H));
      // нагрудник, наплічники, мотузка з паперовими блискавками
      [[8.6, 7.9], [8.4, 6.7], [8.2, 5.5]].forEach(([w, y], i) => { k.box(w, 1.05, 6.6, i % 2 ? blk : 'hoodie', 0, y, 0); k.box(w + .05, .18, 6.65, red, 0, y, 0); });
      k.arms.forEach((a, i) => { const s = i ? 1 : -1; [0, 1, 2].forEach(j => rot(k.box(2.6, 1, 3.4 - j * .15, j % 2 ? red : blk, s * (.35 + j * .12), -.4 - j * 1, 0, a), 0, 0, s * .12)); k.box(2, 1.1, 2.4, red, 0, -3.8, 0, a); });
      for (let i = 0; i < 10; i++) rot(k.box(1, .9, 6.9, wh, -4 + i * .9, 4.35, 0), 0, 0, .5); [-2.6, 0, 2.6].forEach(x => { k.box(.8, .7, .12, wh, x, 3.6, 3.55); k.box(.8, .7, .12, wh, x + .4, 2.95, 3.55); k.box(.7, .7, .12, wh, x, 2.3, 3.55); });
      decal(k, 2.5, 2.5, 60, (g, w, h) => { g.beginPath(); g.arc(w / 2, h / 2, w / 2 - 5, 0, 7); g.fillStyle = '#c92a2a'; g.fill(); txt(g, '鬼', w / 2, h / 2, h * .6, '#f4efe2'); }, 0, 7.4, 3.36);
      // катана
      const kt = grp(k, .5, 7.5, -4.2); kt.rotation.z = -.72; k.box(1.1, 13, .7, blk, 0, -9, 0, kt); k.box(1.2, .5, .8, gold, 0, -6, 0, kt); k.box(1.2, .5, .8, li, 0, -1, 0, kt); k.box(2.2, .5, 2, gold, 0, 4, 0, kt); k.box(.9, 5, .8, red, 0, 4.5, 0, kt); for (let i = 0; i < 4; i++) rot(k.box(.95, .3, .85, wh, 0, 5 + i * 1.1, 0, kt), 0, 0, .5); k.box(1.1, .5, 1, gold, 0, 9.4, 0, kt);
      // сюрикени
      const orb = grp(k, 0, 9.4, 0), sh = []; for (let i = 0; i < 3; i++) { const g = grp(k, 0, 0, 0, orb), q = grp(k, 0, 0, 0, g); for (let j = 0; j < 4; j++) { const w = grp(k, 0, 0, 0, q); w.rotation.z = j * PI / 2; const c = mesh(k, new k.T.ConeGeometry(.62, 1.7, 4), st, 0, 1.1, 0, w); c.scale.z = .3; } const r = mesh(k, new k.T.TorusGeometry(.5, .2, 8, 16), li, 0, 0, 0, q); r.castShadow = false; sh.push([g, q]); }
      k.mats.sole.color.set('#c92a2a');
      k.tick(t => sh.forEach(([g, q], i) => { const a = t * 1.1 + i * PI * 2 / 3; g.position.set(sin(a) * 10, sin(t * 1.7 + i * 2) * 2, cos(a) * 9); g.rotation.set(-.9, 0, 0); q.rotation.z = t * 9; }));
    } };

  /* ---------- 6. Скейтер ---------- */
  COS['costume-skater'] = { name: 'Скейт-бот', c: ['#e2553d', '#4338ca', '#17181c'], glow: '#ffffff', phones: false, plain: true,  fx: 'rare', fxc: '#ffb199',
    info: { description: 'Рюкзак, навушники, широкі шорти й скейт під пахвою', price: 280, level: 3, rarity: 'rare', emotion: 'smile' },
    anim(t, { rig, head, arms }) { const b = sin(t * 5); head.rotation.z = -.07 + sin(t * 2.5) * .06; head.rotation.x = Math.max(0, b) * .09; rig.position.y = Math.max(0, b) * .25; rig.rotation.y = -.08; arms[0].rotation.x = -.25 + b * .1; arms[0].rotation.z = -.12; arms[1].rotation.x = .06; arms[1].rotation.z = .1; },
    extra(k) {
      const blk = k.m('#1b1c22'), ind = k.m('#4338ca'), pk = k.m('#ff5fa2'), wh = k.m('#f4f4f4'), st = metal(k), dr = k.m('#b23e2a'), li = k.m('#b9e83a'), H = k.head;
      // голова-телевізор: задня ступінька, шви, антена
      k.box(9, 7, 1.6, 'hoodie', 0, 1, -5.2, H); k.box(11.2, .25, 9.2, dr, 0, 6.8, 0, H); k.box(.25, 9.1, 9.2, dr, 2.8, 0, -.1, H); [[5.6, 1, 3], [5.6, 7.7, -3.4], [5.6, 1.2, -3.2]].forEach(([x, y, z]) => cyl(k, .3, .2, st, x, y, z, H, 'x'));
      k.box(.25, 5.4, .25, st, 4.2, 9, -2.6, H); const tip = mesh(k, new k.T.SphereGeometry(.6, 14, 10), wh, 4.2, 14.6, -2.6, H);
      // навушники
      [-1, 1].forEach(s => { cyl(k, 2.1, 1.2, wh, s * 6.1, 4.6, -.6, H, 'x'); cyl(k, 1.5, .5, ind, s * 6.75, 4.6, -.6, H, 'x'); k.box(.6, .3, 1.7, wh, s * 6.95, 4.45, -.6, H); k.box(.7, 4, 1.2, blk, s * 5.95, 6.2, -.6, H); }); k.box(12.6, .8, 1.4, blk, 0, 10, -.6, H);
      // кепка козирком назад
      k.box(10.4, 1.4, 8.4, li, 0, 9, 0, H).scale.x = .96; k.box(7, .5, 3.4, li, 0, 9, -5.7, H); decal(k, 3.4, 1.1, 70, (g, w, h) => txt(g, 'in4', w / 2, h / 2, h * .95, '#17181c', { f: 'Manrope,sans-serif' }), 0, 9.72, 4.22, 0, H);
      // тулуб: реактор, лямки, ремінь і шорти
      cyl(k, 1.1, .4, blk, 2, 7.4, 3.05, null, 'z'); const core = cyl(k, .75, .3, new k.T.MeshBasicMaterial({ color: '#fff0c2' }), 2, 7.4, 3.2, null, 'z'); k.box(8.1, .3, 6.1, dr, 0, 6, 0);
      [-3, 3].forEach(x => { k.box(1.1, 5, 6.5, ind, x * .98, 4.6, 0); }); k.box(8.4, 1, 6.4, ind, 0, 4, 0); k.box(1.4, 1.1, .4, st, 0, 3.95, 3.2);
      k.box(8.3, 1.1, 6.3, blk, 0, 3, 0); [-1.95, 1.95].forEach(x => { k.box(3.7, 2, 4, blk, x, 1.9, -.1); k.box(3.75, .3, 4.05, pk, x, 2, -.1); });
      decal(k, 2, 1.6, 60, (g, w, h) => { g.strokeStyle = '#8f7bff'; g.lineWidth = 7; g.lineJoin = 'round'; g.beginPath(); g.moveTo(w * .1, h * .7); g.lineTo(w * .3, h * .2); g.lineTo(w * .5, h * .75); g.lineTo(w * .7, h * .25); g.lineTo(w * .9, h * .8); g.stroke(); }, 1.95, 3.1, 1.95);
      // рюкзак
      k.box(7.4, 6.6, 3.2, ind, 0, 3.6, -4.4); k.box(5.6, 3, 1.1, k.m('#312a94'), 0, 3.9, -6.2); k.box(7.5, .3, 3.3, pk, 0, 8, -4.4); k.box(.3, 1, .3, pk, 2.4, 6.9, -6.3); k.box(1.6, 2.6, 1.8, li, 4.3, 4, -4.4);
      // суглоби-пружини
      k.arms.forEach(a => { for (let i = 0; i < 3; i++) k.box(2 - (i % 2) * .3, .35, 2.4 - (i % 2) * .3, i % 2 ? st : dr, 0, -2.2 + i * .4, 0, a); k.box(2.1, 1.3, 2.5, 'hoodie', 0, -3.8, 0, a); });
      // скейт
      const b = grp(k, 1.75, -3.4, .4, k.arms[1]); b.rotation.x = .1; k.box(.5, 9.4, 3.2, blk, 0, -4.7, 0, b); [-1, 1].forEach(s => { rot(k.box(.5, 1.6, 3.2, blk, .12, s > 0 ? 4.5 : -6, 0, b), 0, 0, -s * .3); [-1, 1].forEach(z => cyl(k, .62, .7, li, .85, s * 3.2, z * 1.1, b, 'z')); k.box(.5, .5, 2.6, st, .5, s * 3.2 - .25, 0, b); });
      decal(k, 3.1, 9.2, 50, (g, w, h) => { g.fillStyle = '#e2553d'; g.fillRect(0, 0, w, h); g.fillStyle = '#4338ca'; g.beginPath(); g.moveTo(0, h * .1); g.lineTo(w, h * .32); g.lineTo(w, h * .5); g.lineTo(0, h * .28); g.fill(); g.fillStyle = '#ffd23f'; g.beginPath(); g.moveTo(0, h * .62); g.lineTo(w, h * .84); g.lineTo(w, h * .92); g.lineTo(0, h * .7); g.fill(); g.beginPath(); g.arc(w / 2, h * .5, w * .4, 0, 7); g.fillStyle = '#f4f4f4'; g.fill(); txt(g, 'in4', w / 2, h * .5, w * .4, '#17181c', { r: -PI / 2, f: 'Manrope,sans-serif' }); }, .27, 0, 0, PI / 2, b);
      // шнурівка
      [-1.9, 1.9].forEach(x => { [0, 1, 2].forEach(i => k.box(1.6, .18, .3, wh, x, 1.98, .9 + i * .6)); k.box(3.05, .8, 1, wh, x, .6, 2.1); });
      k.tick(t => { core.scale.setScalar(.92 + sin(t * 5) * .1); tip.position.x = 4.2 + sin(t * 5) * .1; });
    } };

  /* ---------- 7. Космо-курча ---------- */
  COS['costume-chick'] = { name: 'Космо-курча', c: ['#faf6ee', '#ff6b4a', '#ff6b4a'], glow: '#ffe08a', phones: false, plain: true, fx: 'rare', fxc: '#ffd98a',
    info: { description: 'Перше курча на орбіті: гребінець, крильця і реактивний ранець', price: 300, level: 3, rarity: 'rare', emotion: 'happy' },
    anim(t, { rig, head, arms }) { const j = Math.max(0, sin(t * 1.6)), fl = sin(t * 22) * .35 * j; rig.position.y = j * 2.2; arms[0].rotation.x = arms[1].rotation.x = 0; arms[0].rotation.z = -.25 - j * .7 - fl; arms[1].rotation.z = .25 + j * .7 + fl; head.rotation.z = sin(t * 3) * .05; head.rotation.x = j ? 0 : Math.max(0, sin(t * 6.4)) * .12; },
    extra(k) {
      const wh = k.m('#faf6ee'), gr = k.m('#dcd6c8'), co = k.m('#ff6b4a'), ye = k.m('#ffb52e'), blk = k.m('#23262e'), H = k.head, ball = (r, m, x, y, z, sx, sy, sz, par) => { const b = mesh(k, new k.T.SphereGeometry(r, 24, 16), m, x, y, z, par); b.scale.set(sx, sy, sz); return b; };
      // круглий шолом і козирок-ілюмінатор
      k.box(10, 1, 8, wh, 0, 9, 0, H); k.box(8, .8, 6, wh, 0, 9.9, 0, H); [-1, 1].forEach(s => k.box(.7, 7.4, 7.4, wh, s * 5.7, .8, -.2, H)); k.box(9.6, 7.4, .8, wh, 0, .8, -4.7, H);
      k.box(11, 1.1, 1.9, wh, 0, 8, 5, H); k.box(11, 1.1, 1.9, wh, 0, -.2, 5, H); [-1, 1].forEach(s => k.box(1.1, 7.8, 1.9, wh, s * 5, .5, 5, H)); k.box(8.9, .3, .3, co, 0, 7.75, 5.8, H);
      // гребінець
      [[2.6, 1.5, 11.3], [0, 1.9, 11.8], [-2.7, 1.4, 11.2]].forEach(([z, r, y]) => { cyl(k, r, 1.4, co, 0, y, z, H, 'x'); cyl(k, r * .5, 1.5, k.m('#e24a2c'), 0, y, z, H, 'x'); });
      // дзьобик і борідка
      const bk = mesh(k, new k.T.ConeGeometry(1.1, 2.2, 4), ye, 0, 1, 7, H); bk.rotation.set(PI / 2, PI / 4, 0); [-.6, .6].forEach(x => ball(.7, co, x, -.5, 6, .8, 1.2, .8, H));
      // динаміки
      [-1, 1].forEach(s => { cyl(k, 1.5, .7, gr, s * 6.2, 4.6, -1, H, 'x'); cyl(k, 1.1, .3, blk, s * 6.5, 4.6, -1, H, 'x'); [-.5, 0, .5].forEach(z => k.box(.15, 1.3, .2, gr, s * 6.68, 3.95, -1 + z, H)); });
      // тулуб-яйце
      ball(4.9, wh, 0, 6.2, 0, 1.02, .86, .86); k.box(9, .3, 7.4, gr, 0, 7.7, 0).scale.set(.98, 1, .98);
      k.box(4.8, 1.7, .5, blk, 0, 5.2, 4.1); decal(k, 4.4, 1.4, 70, (g, w, h) => { txt(g, 'КО-КО·01', w / 2, h * .54, h * .62, '#7dffb0', { f: '"JetBrains Mono",monospace', max: w * .94 }); }, 0, 6.05, 4.37, 0, null, true);
      [-2, 2].forEach(x => cyl(k, .35, .3, co, x, 7.4, 4, null, 'z'));
      // крила замість рук
      k.arms.forEach((a, i) => { const s = i ? 1 : -1; ball(2.4, wh, s * .7, -2.4, 0, .42, 1.25, 1, a); [0, 1, 2].forEach(j => ball(1, gr, s * .85, -4.4 + j * .35, -1.4 + j * 1.2, .45, 1, .8, a)); });
      // ранець і хвостик
      k.box(4.6, 4.4, 1.6, gr, 0, 4.4, -4.6); const fl = []; [-1.5, 1.5].forEach(x => { cyl(k, 1, 3.6, co, x, 6.6, -5.8); cyl(k, .5, .9, wh, x, 8.8, -5.8, null, null, .1); cyl(k, .8, .7, blk, x, 4.4, -5.8); const f = mesh(k, new k.T.ConeGeometry(.7, 2.4, 8), glowM(k, '#ffb52e'), x, 2.8, -5.8); f.rotation.x = PI; f.castShadow = false; fl.push(f); });
      // лапки
      [-1.9, 1.9].forEach(x => [-1, 0, 1].forEach(i => k.box(.8, .6, 1.4, ye, x + i * 1.05, .1, 2.9 - Math.abs(i) * .3))); k.mats.sole.color.set('#ffb52e');
      // яйце-супутник
      const e = grp(k, 0, 15, 0); ball(1, k.m('#ffe9b8'), 0, 0, 0, 1, 1.3, 1, e); [-1, 1].forEach(s => k.box(1.7, .1, 1, k.m('#3a5ff0'), s * 2, 0, 0, e));
      k.tick(t => { const j = Math.max(0, sin(t * 1.6)); fl.forEach((f, i) => { f.visible = j > .02; f.scale.set(1, .5 + j + sin(t * 40 + i) * .15, 1); }); e.position.set(cos(t * .9) * 9, 21 + sin(t * 1.3) * .8, -5 + sin(t * .9) * 2.5); e.rotation.set(.4, t, .3); });
    } };

  /* ---------- 8. Нічний дрип ---------- */
  COS['costume-drip'] = { name: 'Нічний дрип', c: ['#1a1b20', '#ffd400', '#1a1b20'], glow: '#ffd400', phones: false, plain: true, fx: 'rare', fxc: '#ffd400',
    info: { description: 'Чорний пуховик, шолом і кросівки, що світяться в темряві', price: 360, level: 4, rarity: 'epic', emotion: 'cool' },
    anim(t, { rig, head, arms }) { const b = sin(t * 3); rig.position.y = Math.max(0, b) * .22; rig.rotation.z = sin(t * 1.5) * .025; head.rotation.z = sin(t * 1.5) * .06; head.rotation.x = Math.max(0, b) * .06; arms[0].rotation.x = -.12; arms[1].rotation.x = -.12; arms[0].rotation.z = -.22 - Math.max(0, b) * .04; arms[1].rotation.z = .22 + Math.max(0, b) * .04; },
    extra(k) {
      const puf = new k.T.MeshStandardMaterial({ color: '#3b3f4b', roughness: .34, metalness: .1, flatShading: true }), blk = k.m('#121318'), dk = k.m('#30333c'), ye = k.m('#ffd400', '#ffb000'), neon = glowM(k, '#ffd400'), st = metal(k, '#9aa1ad'), H = k.head;
      k.mats.hoodie.roughness = .3; k.mats.base.color.set('#121318');
      // шолом: скруглений верх і чорне скло
      k.box(9.8, .9, 7.8, 'hoodie', 0, 9, 0, H); k.box(7.6, .6, 5.6, 'hoodie', 0, 9.9, 0, H); [-1, 1].forEach(s => k.box(.5, 7.2, 7.2, 'hoodie', s * 5.65, .9, 0, H)); k.box(10.6, .35, .4, dk, 0, 8.2, 4.5, H); k.box(1.2, .35, 7.9, dk, 0, 9.9, 0, H); k.box(.4, .3, 5.7, neon, 0, 10.4, 0, H);
      // навушники зі світлодіодами
      const leds = []; [-1, 1].forEach(s => { cyl(k, 2.5, 1.1, blk, s * 6.2, 4.6, -.4, H, 'x'); cyl(k, 1.7, .9, dk, s * 6.7, 4.6, -.4, H, 'x'); cyl(k, .8, .3, ye, s * 7.15, 4.6, -.4, H, 'x'); for (let i = 0; i < 14; i++) { const a = i / 14 * PI * 2, m = new k.T.MeshBasicMaterial({ color: '#ffd400' }); const l = mesh(k, new k.T.BoxGeometry(.3, .42, .42), m, s * 6.72, 4.6 + sin(a) * 2.1, -.4 + cos(a) * 2.1, H); l.castShadow = false; leds.push([m, i]); } });
      [0, 1, 2].forEach(i => k.box(.8, .8, .8, dk, 3.6 - i * .2, 8.8 - i * .9, -4.7 - i * .2, H));
      // пуховик: стьобані валики
      [[8.9, 6.9, 4], [9.3, 7.3, 5.45], [9.1, 7.1, 6.9]].forEach(([w, d, y]) => { k.box(w, 1.3, d, puf, 0, y, 0); k.box(w - .8, 1.42, d + .3, puf, 0, y - .06, 0); }); k.box(10.4, 1.5, 8.4, puf, 0, 8.2, 0); k.box(9.6, 1.7, 8.9, puf, 0, 8.1, 0);
      k.box(.35, 4.9, .3, st, 0, 4.1, 3.75); k.box(.5, 1, .25, ye, 0, 7.5, 4.2); [-1, 1].forEach(s => rot(k.box(.18, 1.6, .2, st, s * 2.7, 4.5, 3.78), 0, 0, s * .25));
      decal(k, 2.6, 1.2, 80, (g, w, h) => txt(g, 'in4', w / 2, h / 2, h * .95, '#ffd400', { f: 'Manrope,sans-serif' }), 2.3, 7.25, 3.82, 0, null, true);
      k.arms.forEach((a, i) => { const s = i ? 1 : -1; [-1.3, -2.55, -3.8].forEach((y, j) => { k.box(2.7, 1.15, 3, puf, s * .2, y, 0, a); k.box(2.4, 1.27, 3.2, puf, s * .2, y - .06, 0, a); }); k.box(1.9, 1.2, 2.1, blk, 0, -5, 0, a); [-.35, .35].forEach(z => k.box(.12, 3.5, .28, neon, s * 1.58, -3.75, z, a)); });
      k.box(9.35, .3, 7.35, neon, 0, 3.85, 0); [-1, 1].forEach(s => k.box(.3, 6.6, .3, neon, s * 4.95, 1.2, 4.62, H)); k.box(10.2, .3, .3, neon, 0, .75, 4.62, H);
      // штани карго й кросівки
      [-1.9, 1.9].forEach(x => { k.box(3, 2, 3.2, blk, x, 2.2, 0); k.box(.4, 1.1, 1.6, dk, x + Math.sign(x) * 1.6, 2.5, 0); k.box(3.1, .35, 1.4, dk, x, 1.9, 1.3); k.box(3.1, .5, .4, neon, x, .05, 2.6); [-1.1, 0, 1.1].forEach(z => k.box(3.3, .35, .6, ye, x, 0, z + .4)); });
      k.mats.sole.color.set('#ffd400'); k.mats.sole.emissive.set('#c89a00');
      k.tick(t => leds.forEach(([m, i]) => { const a = ((i / 14 - t * .7) % 1 + 1) % 1; const b = a < .4 ? 1 : .28; m.color.setRGB(b, .83 * b, 0); }));
    } };

  Object.keys(COS).forEach(id => { R.COSTUMES[id] = Object.assign({ wip: true }, COS[id]); });
  R.WIP = { emotions: Object.keys(EMO), costumes: Object.keys(COS) };
})();
