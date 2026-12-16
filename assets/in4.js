/* in4 — зв'язок з базою (Supabase) і спільні дрібниці */
const IN4 = {
  url: 'https://fdsqpjgaeczjvuyhtczk.supabase.co',
  key: 'sb_publishable_eh4-relklduaxmz7EkGOSg_9MH_6-2p',
  lessons: 'https://in4matika.org.ua/'
};

async function rpc(fn, args = {}) {
  let r;
  try {
    r = await fetch(`${IN4.url}/rest/v1/rpc/${fn}`, {
      method: 'POST',
      headers: { apikey: IN4.key, 'Content-Type': 'application/json' },
      body: JSON.stringify(args)
    });
  } catch (e) {
    throw Object.assign(new Error('Немає зв\'язку з сервером. Перевір інтернет.'), { hint: 'net' });
  }
  const t = await r.text();
  let d = null;
  try { d = t ? JSON.parse(t) : null; } catch { d = t; }
  if (!r.ok) {
    const e = new Error((d && d.message) || 'Щось пішло не так. Спробуй ще раз.');
    e.hint = d && d.hint;
    throw e;
  }
  return d;
}

const store = {
  get(k) { try { return localStorage.getItem(k); } catch { return null; } },
  set(k, v) { try { v == null ? localStorage.removeItem(k) : localStorage.setItem(k, v); } catch {} }
};

const $ = (s, el = document) => el.querySelector(s);
const $$ = (s, el = document) => [...el.querySelectorAll(s)];
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const fmt = n => Number(n || 0).toLocaleString('uk-UA');

function toast(msg) {
  let t = $('#toast');
  if (!t) { t = document.createElement('div'); t.id = 'toast'; t.className = 'toast'; t.setAttribute('role', 'status'); document.body.append(t); }
  t.textContent = msg; t.classList.add('on');
  clearTimeout(t._h); t._h = setTimeout(() => t.classList.remove('on'), 2600);
}

function ago(ts) {
  if (!ts) return 'ще не заходив';
  const s = (Date.now() - new Date(ts)) / 1000;
  if (s < 60) return 'щойно';
  if (s < 3600) return Math.floor(s / 60) + ' хв тому';
  if (s < 86400) return Math.floor(s / 3600) + ' год тому';
  if (s < 86400 * 7) return Math.floor(s / 86400) + ' дн тому';
  return new Date(ts).toLocaleDateString('uk-UA');
}

function when(ts) {
  return new Date(ts).toLocaleString('uk-UA', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' });
}

/* Тимчасовий піксельний персонаж (на етапі 3 його замінить 3D-воксельний) */
function pixelHero(av = {}, size = 96) {
  const skin = av.skin || '#f5c9a0', shirt = av.shirt || '#3a5ff0', hair = av.hair || '#3b2414', pants = av.pants || '#16161b';
  const P = [
    '..HHHH..',
    '.HHHHHH.',
    '.HSSSSH.',
    '.SKSSKS.',
    '.SSSSSS.',
    '..SMMS..',
    '.TTTTTT.',
    'STTTTTTS',
    'S.TTTT.S',
    '..PPPP..',
    '..P..P..',
    '.BB..BB.'
  ];
  const col = { H: hair, S: skin, K: '#16161b', M: '#c2574a', T: shirt, P: pants, B: '#16161b' };
  let r = '';
  P.forEach((row, y) => [...row].forEach((c, x) => { if (col[c]) r += `<rect x="${x}" y="${y}" width="1.02" height="1.02" fill="${col[c]}"/>`; }));
  return `<svg viewBox="0 0 8 12" width="${size * 8 / 12}" height="${size}" shape-rendering="crispEdges" aria-hidden="true">${r}</svg>`;
}

function badgeChip(b) {
  const ic = window.In4Badges ? `<span class="e art">${In4Badges.svg(b, 26)}</span>` : `<span class="e">${esc(b.emoji)}</span>`;
  return `<span class="badge bc-${esc(b.color || 'lime')}" title="${esc(b.description || '')}">${ic}${esc(b.name)}</span>`;
}
