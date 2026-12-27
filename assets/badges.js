/* in4 — візуальні бейджі (SVG). In4Badges.svg(badge, size) · In4Badges.top(rank, size) */
(function () {
  const PAL = { lime: ['#d3f75b', '#9cc52a'], blue: ['#6f8cff', '#3a5ff0'], pink: ['#ff8ec0', '#f2559b'], vio: ['#cdb8ff', '#9b7bf0'],
    red: ['#ff8a70', '#ff4632'], gold: ['#ffe27a', '#f2b51c'], silver: ['#f4f6fa', '#b7bfcc'], bronze: ['#ffd1a8', '#d9894a'] };
  let uid = 0;
  const grad = (id, [a, b]) => `<linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient>`;
  const pix = (rows, col, x0, y0, s) => rows.map((r, y) => [...r].map((c, x) => col[c] ? `<rect x="${x0 + x * s}" y="${y0 + y * s}" width="${s + .1}" height="${s + .1}" fill="${col[c]}"/>` : '').join('')).join('');
  const wrap = (size, title, defs, body) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="${size}" height="${size}" role="img" aria-label="${title}"><title>${title}</title><defs>${defs}</defs>${body}</svg>`;
  const hex = 'M50 4 L90 27 L90 73 L50 96 L10 73 L10 27 Z';
  const ink = '#16161b';

  /* ---- етапи: шестикутні медалі ---- */
  function milestone(b, size, icon, c) {
    const g = 'g' + (++uid);
    return wrap(size, b.name, grad(g, PAL[c]),
      `<path d="${hex}" fill="${ink}"/><path d="M50 10 L84 30 L84 70 L50 90 L16 70 L16 30 Z" fill="url(#${g})"/>
       <path d="M50 10 L84 30 L84 42 L50 22 L16 42 L16 30 Z" fill="#fff" opacity=".28"/>${icon}`);
  }
  const ICON = {
    beginner: `<path d="M50 70 V48" stroke="${ink}" stroke-width="6" stroke-linecap="round"/><path d="M50 52 C38 52 32 44 32 34 C44 34 50 40 50 52Z" fill="#2f9e44" stroke="${ink}" stroke-width="3.5"/><path d="M50 46 C62 46 69 38 69 28 C57 28 50 34 50 46Z" fill="#6cc04a" stroke="${ink}" stroke-width="3.5"/><rect x="36" y="68" width="28" height="9" rx="3" fill="${ink}"/>`,
    hacker: `<rect x="24" y="30" width="52" height="38" rx="6" fill="${ink}"/><path d="M32 42 L41 49 L32 56" fill="none" stroke="#d3f75b" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/><rect x="45" y="53" width="18" height="5" rx="2" fill="#d3f75b"/><rect x="38" y="70" width="24" height="5" rx="2" fill="${ink}"/>`,
    survivor: `<path d="M50 24 L70 32 V50 C70 63 61 71 50 76 C39 71 30 63 30 50 V32 Z" fill="${ink}"/><path d="M50 40 C46 33 36 36 38 44 C40 50 50 56 50 56 C50 56 60 50 62 44 C64 36 54 33 50 40Z" fill="#ff4632"/>`
  };

  /* ---- за оцінки: мемні голови (власний малюнок) ---- */
  function grade(b, size, n) {
    const g = 'g' + (++uid), c = n === 12 ? PAL.gold : n === 11 ? PAL.pink : PAL.lime;
    const face = {
      10: // «На впевнених» — самовпевнена напівусмішка
        `<path d="M36 45 Q42 41 48 45" fill="none" stroke="${ink}" stroke-width="3.5" stroke-linecap="round"/><path d="M54 45 Q60 41 66 45" fill="none" stroke="${ink}" stroke-width="3.5" stroke-linecap="round"/>
         <path d="M36 46 H48" stroke="${ink}" stroke-width="5" stroke-linecap="round"/><path d="M54 46 H66" stroke="${ink}" stroke-width="5" stroke-linecap="round"/>
         <path d="M34 38 L47 41" stroke="${ink}" stroke-width="3" stroke-linecap="round"/><path d="M55 41 L68 36" stroke="${ink}" stroke-width="3" stroke-linecap="round"/>
         <path d="M40 62 Q52 66 64 57" fill="none" stroke="${ink}" stroke-width="3.5" stroke-linecap="round"/>`,
      11: // «Сюдиии» — захоплений крик
        `<circle cx="40" cy="44" r="7" fill="#fff" stroke="${ink}" stroke-width="3"/><circle cx="62" cy="44" r="7" fill="#fff" stroke="${ink}" stroke-width="3"/><circle cx="41" cy="45" r="2.6" fill="${ink}"/><circle cx="61" cy="45" r="2.6" fill="${ink}"/>
         <path d="M34 33 L45 36" stroke="${ink}" stroke-width="3" stroke-linecap="round"/><path d="M57 36 L68 33" stroke="${ink}" stroke-width="3" stroke-linecap="round"/>
         <ellipse cx="51" cy="63" rx="10" ry="9" fill="${ink}"/><ellipse cx="51" cy="67" rx="6" ry="3.5" fill="#ff6b8a"/>
         <path d="M78 22 l3 7 7 3 -7 3 -3 7 -3 -7 -7 -3 7 -3Z" fill="#fff"/><path d="M20 66 l2 4 4 2 -4 2 -2 4 -2 -4 -4 -2 4 -2Z" fill="#fff"/>`,
      12: // «Іхпторовлщь» — легенда без слів, з короною
        `<path d="M33 22 L39 30 L45 18 L51 30 L57 18 L63 30 L69 22 L67 34 H35 Z" fill="#ffc928" stroke="${ink}" stroke-width="3" stroke-linejoin="round"/>
         <path d="M35 46 L44 50 M35 50 L44 46" stroke="${ink}" stroke-width="3.5" stroke-linecap="round"/><path d="M58 46 L67 50 M58 50 L67 46" stroke="${ink}" stroke-width="3.5" stroke-linecap="round"/>
         <path d="M36 58 Q51 80 66 58 Z" fill="${ink}"/><path d="M41 60 H61" stroke="#fff" stroke-width="3"/>
         <path d="M28 44 q-4 6 0 10" fill="none" stroke="#5fd0ff" stroke-width="3" stroke-linecap="round"/><path d="M74 44 q4 6 0 10" fill="none" stroke="#5fd0ff" stroke-width="3" stroke-linecap="round"/>`
    }[n];
    return wrap(size, b.name, grad(g, c),
      `<circle cx="50" cy="50" r="46" fill="${ink}"/><circle cx="50" cy="50" r="41" fill="url(#${g})"/>
       <ellipse cx="51" cy="54" rx="27" ry="29" fill="#fff" stroke="${ink}" stroke-width="3.5"/>${face}
       <rect x="33" y="82" width="34" height="14" rx="7" fill="${ink}"/><text x="50" y="93" text-anchor="middle" font-family="Unbounded,Arial Black,sans-serif" font-weight="900" font-size="11" fill="${n === 12 ? '#ffc928' : '#fff'}">${n}</text>`);
  }

  /* ---- колекційні: піксельні наліпки ---- */
  const COL = {
    'col-cat': { bg: PAL.vio, px: ['.#....#.', '##....##', '########', '#.##.##.', '########', '###..###', '.######.', '..#..#..'], col: { '#': '#ffb347' }, eyes: [[2, 3], [5, 3]] },
    'col-ghost': { bg: PAL.blue, px: ['..####..', '.######.', '########', '##.##.##', '########', '########', '########', '#.##.##.'], col: { '#': '#ffffff' } },
    'col-rocket': { bg: PAL.red, px: ['...##...', '..####..', '..#..#..', '..####..', '..####..', '.######.', '##.##.##', '...@@...'], col: { '#': '#f4f6fa', '@': '#ffc928' } },
    'col-dragon': { bg: PAL.lime, px: ['.##.....', '####.#.#', '#.######', '######..', '.#####..', '.######.', '.##..##.', '.#....#.'], col: { '#': '#2f9e44' } }
  };
  function collectible(b, size) {
    const d = COL[b.art], g = 'g' + (++uid);
    let eyes = (d.eyes || []).map(([x, y]) => `<rect x="${22 + x * 7}" y="${20 + y * 7}" width="7" height="7" fill="${ink}"/>`).join('');
    return wrap(size, b.name, grad(g, d.bg),
      `<rect x="4" y="4" width="92" height="92" rx="22" fill="#fff"/><rect x="9" y="9" width="82" height="82" rx="18" fill="url(#${g})" stroke="${ink}" stroke-width="3"/>
       ${pix(d.px, d.col, 22, 20, 7)}${eyes}<path d="M14 26 Q14 14 26 14" fill="none" stroke="#fff" stroke-width="4" stroke-linecap="round" opacity=".7"/>`);
  }

  /* ---- особливі: кругла медаль з іконкою ---- */
  const SPECIAL = {
    'first-print': `<rect x="30" y="34" width="40" height="22" rx="4" fill="${ink}"/><rect x="36" y="24" width="28" height="12" fill="#fff" stroke="${ink}" stroke-width="3"/><rect x="36" y="52" width="28" height="22" fill="#fff" stroke="${ink}" stroke-width="3"/><text x="50" y="68" text-anchor="middle" font-family="JetBrains Mono,monospace" font-weight="700" font-size="9" fill="#3a5ff0">print</text><circle cx="63" cy="44" r="3" fill="#d3f75b"/>`,
    helper: `<path d="M50 72 C34 61 26 52 26 42 C26 33 33 27 41 29 C45 30 48 33 50 36 C52 33 55 30 59 29 C67 27 74 33 74 42 C74 52 66 61 50 72Z" fill="#fff" stroke="${ink}" stroke-width="4"/><path d="M40 47 L47 54 L61 40" fill="none" stroke="#f2559b" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>`,
    'bug-hunter': `<ellipse cx="50" cy="54" rx="15" ry="19" fill="${ink}"/><circle cx="50" cy="33" r="9" fill="${ink}"/><path d="M50 37 V72" stroke="#ff4632" stroke-width="3"/>
      <path d="M35 46 L24 40 M35 56 L22 56 M36 66 L25 73 M65 46 L76 40 M65 56 L78 56 M64 66 L75 73 M45 26 L39 18 M55 26 L61 18" stroke="${ink}" stroke-width="3.5" stroke-linecap="round"/>
      <circle cx="50" cy="50" r="28" fill="none" stroke="#ff4632" stroke-width="4"/><path d="M30 70 L70 30" stroke="#ff4632" stroke-width="4"/>`
  };
  function medal(b, size, inner) {
    const g = 'g' + (++uid), c = PAL[b.color] || PAL.lime;
    return wrap(size, b.name, grad(g, c),
      `<circle cx="50" cy="50" r="46" fill="${ink}"/><circle cx="50" cy="50" r="41" fill="url(#${g})"/>
       <circle cx="50" cy="50" r="35" fill="none" stroke="#fff" stroke-width="2" stroke-dasharray="3 4" opacity=".7"/>${inner}`);
  }

  /* ---- конструктор: дизайн задає вчитель в адмінці ---- */
  const SHAPES = {
    circle: { name: 'Коло', d: 'M50 6 A44 44 0 1 1 49.99 6 Z' },
    hex: { name: 'Шестикутник', d: hex.replace('M50 4', 'M50 5').replace('L90 27 L90 73 L50 96 L10 73 L10 27', 'L89 27.5 L89 72.5 L50 95 L11 72.5 L11 27.5') },
    shield: { name: 'Щит', d: 'M50 5 L88 17 V47 C88 71 71 86 50 95 C29 86 12 71 12 47 V17 Z' },
    square: { name: 'Наліпка', d: 'M28 7 H72 Q93 7 93 28 V72 Q93 93 72 93 H28 Q7 93 7 72 V28 Q7 7 28 7 Z' },
    diamond: { name: 'Ромб', d: 'M50 4 Q53 4 56 7 L93 44 Q96 50 93 56 L56 93 Q50 97 44 93 L7 56 Q4 50 7 44 L44 7 Q47 4 50 4 Z' },
    burst: { name: 'Печатка', d: (() => { let p = ''; for (let i = 0; i < 32; i++) { const a = Math.PI * 2 * i / 32 - Math.PI / 2, r = i % 2 ? 40 : 46; p += (i ? 'L' : 'M') + (50 + r * Math.cos(a)).toFixed(2) + ' ' + (50 + r * Math.sin(a)).toFixed(2) + ' '; } return p + 'Z'; })() },
    flower: { name: 'Квітка', d: (() => { let p = ''; const n = 8; for (let i = 0; i < n; i++) { const a0 = Math.PI * 2 * i / n - Math.PI / 2, a1 = Math.PI * 2 * (i + 1) / n - Math.PI / 2, am = (a0 + a1) / 2;
      const P = (a, r) => (50 + r * Math.cos(a)).toFixed(2) + ' ' + (50 + r * Math.sin(a)).toFixed(2);
      p += (i ? '' : 'M' + P(a0, 36) + ' ') + 'Q' + P(am, 58) + ' ' + P(a1, 36) + ' '; } return p + 'Z'; })() },
    star: { name: 'Зірка', d: (() => { let p = ''; for (let i = 0; i < 10; i++) { const a = Math.PI * 2 * i / 10 - Math.PI / 2, r = i % 2 ? 21 : 47; p += (i ? 'L' : 'M') + (50 + r * Math.cos(a)).toFixed(2) + ' ' + (52 + r * Math.sin(a)).toFixed(2) + ' '; } return p + 'Z'; })() }
  };
  const PRESET = { lime: '#c6ef4a', blue: '#4f73f5', pink: '#f2559b', vio: '#a98af2', red: '#ff5b3a', gold: '#f5c032', silver: '#c9d0dc', bronze: '#d9894a', ink: '#2b2b35', mint: '#3fd8a6' };
  const hx = c => { c = String(c || '').trim(); if (PRESET[c]) c = PRESET[c]; return /^#[0-9a-f]{6}$/i.test(c) ? c : '#4f73f5'; };
  const mix = (c, t, k) => { const a = parseInt(hx(c).slice(1), 16), b = parseInt(t.slice(1), 16); const ch = s => Math.round(((a >> s) & 255) * (1 - k) + ((b >> s) & 255) * k);
    return '#' + [16, 8, 0].map(s => ch(s).toString(16).padStart(2, '0')).join(''); };
  const lum = c => { const n = parseInt(hx(c).slice(1), 16); const f = v => { v /= 255; return v < .04 ? v / 12.9 : Math.pow((v + .055) / 1.055, 2.4); };
    return .2126 * f(n >> 16 & 255) + .7152 * f(n >> 8 & 255) + .0722 * f(n & 255); };
  const onC = c => lum(c) > .42 ? ink : '#fff';
  const xe = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const sc = k => `transform="translate(50 50) scale(${k}) translate(-50 -50)"`;

  function design(d, size, title) {
    d = d || {}; size = size || 64; title = xe(title || d.label || 'Бейдж');
    const sh = (SHAPES[d.shape] || SHAPES.circle).d, c1 = hx(d.c1), c2 = d.c2 ? hx(d.c2) : mix(c1, '#000000', .28);
    const n = ++uid, g = 'cg' + n, cl = 'cc' + n, ci = 'ci' + n;
    const label = String(d.label || '').trim().slice(0, 12), hasL = !!label;
    const full = d.content === 'image' && d.img && d.fit === 'full';
    let defs = `<linearGradient id="${g}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${c1}"/><stop offset="1" stop-color="${c2}"/></linearGradient>
      <clipPath id="${cl}"><path d="${sh}"/></clipPath><clipPath id="${ci}"><path d="${sh}" ${sc(.8)}/></clipPath>`;
    let body = `<path d="${sh}" fill="${ink}" ${sc(1.04)}/><path d="${sh}" fill="url(#${g})"/>`;
    if (d.rays && !full) {
      let r = ''; for (let i = 0; i < 16; i++) { const a = Math.PI * 2 * i / 16; r += `<path d="M50 50 L${(50 + 80 * Math.cos(a)).toFixed(1)} ${(50 + 80 * Math.sin(a)).toFixed(1)} L${(50 + 80 * Math.cos(a + .2)).toFixed(1)} ${(50 + 80 * Math.sin(a + .2)).toFixed(1)}Z"/>`; }
      body += `<g clip-path="url(#${cl})" fill="#fff" opacity=".16">${r}</g>`;
    }
    if (full) body += `<image href="${xe(d.img)}" x="0" y="0" width="100" height="100" preserveAspectRatio="xMidYMid slice" clip-path="url(#${cl})"/>`;
    if (d.ring !== false && !full) body += `<path d="${sh}" fill="none" stroke="#fff" stroke-width="2.4" stroke-dasharray="3 4" opacity=".75" ${sc(.84)}/>`;
    const cy = hasL ? 47 : 52, fg = onC(c1);
    if (d.content === 'image' && d.img && !full) {
      body += `<image href="${xe(d.img)}" x="10" y="10" width="80" height="80" preserveAspectRatio="xMidYMid slice" clip-path="url(#${ci})"/>
        <path d="${sh}" fill="none" stroke="${ink}" stroke-width="3" ${sc(.8)}/>`;
    } else if (d.content === 'text') {
      const t = String(d.text || '').trim().slice(0, 5) || '?', fs = [0, 40, 36, 28, 22, 18][t.length];
      body += `<text x="50" y="${cy + fs * .36}" text-anchor="middle" font-family="Unbounded,Arial Black,sans-serif" font-weight="900" font-size="${fs}" fill="${fg}" stroke="${fg === '#fff' ? ink : 'none'}" stroke-width="${fs / 14}" paint-order="stroke" letter-spacing="-1">${xe(t)}</text>`;
    } else if (!full && d.content !== 'none') {
      body += `<text x="50" y="${cy + 13}" text-anchor="middle" font-size="${hasL ? 34 : 38}">${xe(String(d.emoji || '🏅').slice(0, 8))}</text>`;
    }
    if (d.gloss !== false) body += `<ellipse cx="38" cy="22" rx="30" ry="14" fill="#fff" opacity=".22" clip-path="url(#${cl})" transform="rotate(-18 38 22)"/>`;
    if (full) body += `<path d="${sh}" fill="none" stroke="${ink}" stroke-width="4.5"/>`;
    if (hasL) {
      const rc = d.rc ? hx(d.rc) : ink, fs = Math.min(10.5, 92 / Math.max(label.length, 1));
      body += `<path d="M4 70 L14 67 V87 L4 90 L9 80 Z" fill="${mix(rc, '#000000', .35)}"/><path d="M96 70 L86 67 V87 L96 90 L91 80 Z" fill="${mix(rc, '#000000', .35)}"/>
        <rect x="11" y="66" width="78" height="20" rx="5" fill="${rc}" stroke="${ink}" stroke-width="2.5"/>
        <text x="50" y="${76 + fs * .36}" text-anchor="middle" font-family="Unbounded,Arial Black,sans-serif" font-weight="900" font-size="${fs.toFixed(1)}" fill="${d.rc ? onC(rc) : c1 === PRESET.ink ? '#d3f75b' : mix(c1, '#ffffff', .25)}">${xe(label.toUpperCase())}</text>`;
    }
    return wrap(size, title, defs, body);
  }

  /* кеш дизайнів з бази: один запит на сесію, далі з localStorage */
  const KEY = 'in4.badgeDesigns';
  let DEF = {};
  try { DEF = (JSON.parse(localStorage.getItem(KEY) || '{}').designs) || {}; } catch (e) {}
  let loading = null;
  function load() {
    if (loading) return loading;
    loading = (async () => {
      if (typeof rpc !== 'function') return;
      let ver = null; try { ver = JSON.parse(localStorage.getItem(KEY) || '{}').ver || null; } catch (e) {}
      try {
        const r = await Promise.race([rpc('badge_designs', { p_ver: ver }), new Promise((_, no) => setTimeout(() => no(new Error('timeout')), 4000))]);
        if (r && r.designs) { DEF = r.designs; try { localStorage.setItem(KEY, JSON.stringify(r)); } catch (e) {} }
      } catch (e) {}
    })();
    return loading;
  }
  function remember(id, d) { if (id) { if (d) DEF[id] = d; else delete DEF[id]; } }

  /* бейдж за Краба-404: той самий малюнок, що й у boss/src/main.js */
  const CRAB = `<g transform="scale(.5)"><g stroke="#16161b" stroke-width="6" stroke-linejoin="round" stroke-linecap="round"><path d="M100 194c-52 0-84-30-84-72 0-24 11-38 21-52 3 11 8 16 14 18-3-25 7-45 25-58-1 14 4 22 11 27 2-20 9-36 23-49 1 22 12 32 24 45 5-6 7-13 6-21 18 14 27 33 24 56 6-3 10-9 12-16 8 13 12 28 12 48 0 44-34 74-88 74z" fill="#ff5a14"/><path d="M100 188c-42 0-68-24-68-58 0-16 6-27 13-36 4 9 9 12 15 13-2-18 5-32 17-42 1 11 6 17 13 20 2-13 7-23 15-31 3 16 12 23 20 33 5-4 7-9 8-15 11 11 15 24 13 38 5-2 8-6 10-11 6 9 9 19 9 31 0 35-26 58-65 58z" fill="#ffc928" stroke="none"/><path d="M150 128l40-22c7-4 13 6 6 10l-40 24z" fill="#3b4052"/><ellipse cx="96" cy="136" rx="70" ry="40" fill="#23262f"/><ellipse cx="96" cy="131" rx="60" ry="31" fill="#4a5064" stroke-width="4"/><path d="M58 140l-16 7M62 149l-13 11M134 140l16 7M130 149l13 11" fill="none" stroke-width="8"/><path d="M52 112c-19 0-29-15-25-32 7 7 12 7 16 4-4-8-2-16 4-22 14 9 19 27 9 44z" fill="#e0232e"/><path d="M140 112c19 0 29-15 25-32-7 7-12 7-16 4 4-8 2-16-4-22-14 9-19 27-9 44z" fill="#e0232e"/><path d="M48 130c0-26 20-41 48-41s48 15 48 41c0 16-20 26-48 26s-48-10-48-26z" fill="#e0232e"/><path d="M80 91V78M112 91V78" fill="none"/><circle cx="80" cy="72" r="11" fill="#fff"/><circle cx="112" cy="72" r="11" fill="#fff"/><path d="M75 67l10 10m0-10-10 10M107 67l10 10m0-10-10 10" stroke-width="4"/><path d="M83 134c4-8 22-8 26 0" fill="none" stroke-width="5"/></g><path d="M62 112c6-9 16-14 27-15" fill="none" stroke="#ff8f7a" stroke-width="6" stroke-linecap="round"/><path d="M70 120l12 12M90 108l14 14M112 108l12 12" stroke="#7d0d16" stroke-width="5" stroke-linecap="round" opacity=".75"/><g fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round" opacity=".85"><path d="M60 52c-6-8 6-12 0-20M132 50c-6-8 6-12 0-20"/></g><path d="M44 168h112l-9 24H53z" fill="#d3f75b" stroke="#16161b" stroke-width="6" stroke-linejoin="round"/><text x="100" y="186" text-anchor="middle" font-family="Unbounded,Arial Black,sans-serif" font-weight="900" font-size="15" fill="#16161b">БОС №1</text></g>`;

  function svg(b, size) {
    size = size || 64;
    const a = b.art || '';
    if (a === 'boss-crab') return wrap(size, b.name, '', CRAB);
    if (a === 'custom' || b.design) {
      const d = b.design || DEF[b.id];
      if (d) return design(d, size, b.name);
    }
    if (ICON[a]) return milestone(b, size, ICON[a], a === 'beginner' ? 'lime' : a === 'hacker' ? 'blue' : 'red');
    if (a.startsWith('grade-')) return grade(b, size, +a.slice(6));
    if (COL[a]) return collectible(b, size);
    if (SPECIAL[a]) return medal(b, size, SPECIAL[a]);
    // бейдж, створений вчителем: медаль з емодзі
    return medal(b, size, `<text x="50" y="62" text-anchor="middle" font-size="34">${String(b.emoji || '🏅').replace(/[<>&]/g, '')}</text>`);
  }

  /* ТОП-N: стрічка з номером */
  function top(rank, size) {
    size = size || 64;
    const g = 'g' + (++uid), h = 'h' + uid;
    const c = rank === 1 ? ['#fff1a6', '#f2b51c', '#b37a00'] : rank === 2 ? ['#ffffff', '#c3cad6', '#7f8899'] : rank === 3 ? ['#ffd9b5', '#d9894a', '#8f4f1c'] : ['#cfe0ff', '#6f8cff', '#2343c8'];
    const rib = rank === 1 ? ['#e8323c', '#ffffff'] : rank === 2 ? ['#3a5ff0', '#ffffff'] : rank === 3 ? ['#2f9e44', '#ffffff'] : ['#16161b', '#d3f75b'];
    return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="${size}" height="${size}" role="img" aria-label="ТОП-${rank}"><title>ТОП-${rank}</title>
      <defs><linearGradient id="${g}" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${c[0]}"/><stop offset=".55" stop-color="${c[1]}"/><stop offset="1" stop-color="${c[2]}"/></linearGradient>
      <linearGradient id="${h}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${c[1]}"/><stop offset="1" stop-color="${c[0]}"/></linearGradient></defs>
      <path d="M18 2 H40 L58 44 H40 Z" fill="${ink}"/><path d="M22 2 H37 L53 40 H42 Z" fill="${rib[0]}"/><path d="M28 2 H32 L47 40 H44 Z" fill="${rib[1]}"/>
      <path d="M82 2 H60 L42 44 H60 Z" fill="${ink}"/><path d="M78 2 H63 L47 40 H58 Z" fill="${rib[0]}"/><path d="M72 2 H68 L53 40 H56 Z" fill="${rib[1]}"/>
      <rect x="38" y="38" width="24" height="10" rx="3" fill="${ink}"/><rect x="41" y="40" width="18" height="6" rx="2" fill="url(#${h})"/>
      <circle cx="50" cy="68" r="31" fill="${ink}"/><circle cx="50" cy="68" r="27" fill="url(#${g})"/>
      <circle cx="50" cy="68" r="21" fill="none" stroke="${c[2]}" stroke-width="2" opacity=".55"/>
      <path d="M36 82 q-8 -10 -4 -24 M64 82 q8 -10 4 -24" fill="none" stroke="${c[2]}" stroke-width="2.4" stroke-linecap="round" opacity=".7"/>
      <path d="M30 70 l-4 -3 M31 63 l-5 -1 M34 57 l-4 -3 M70 70 l4 -3 M69 63 l5 -1 M66 57 l4 -3" stroke="${c[2]}" stroke-width="2.4" stroke-linecap="round" opacity=".7"/>
      <path d="M36 52 A22 22 0 0 1 60 48" fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round" opacity=".6"/>
      <text x="50" y="${rank > 9 ? 77 : 79}" text-anchor="middle" font-family="Unbounded,Arial Black,sans-serif" font-weight="900" font-size="${rank > 9 ? 20 : 28}" fill="${ink}">${rank}</text>
      <rect x="35" y="87" width="30" height="11" rx="5.5" fill="${ink}"/><text x="50" y="95.5" text-anchor="middle" font-family="Unbounded,Arial Black,sans-serif" font-weight="900" font-size="8" fill="${c[0]}">ТОП</text>
    </svg>`;
  }

  window.In4Badges = { svg, top, design, load, remember, SHAPES, PRESET };
})();
