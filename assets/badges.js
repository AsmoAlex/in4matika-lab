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

  function svg(b, size) {
    size = size || 64;
    const a = b.art || '';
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

  window.In4Badges = { svg, top };
})();
