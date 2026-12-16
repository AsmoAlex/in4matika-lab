/* in4 — фони для персонажа. Малюються на canvas, анімовані.
   In4Bg.LIST · In4Bg.paint(g,w,h,t,id,gy) · In4Bg.fg(...) · In4Bg.url(id,w,h,layer,gy) · In4Bg.attach(el,id) */
(function () {
  const TAU = Math.PI * 2;
  const rnd = i => { const x = Math.sin(i * 127.1 + 311.7) * 43758.5453; return x - Math.floor(x); };
  const lg = (g, y0, y1, stops) => { const gr = g.createLinearGradient(0, y0, 0, y1); stops.forEach(([o, c]) => gr.addColorStop(o, c)); return gr; };

  /* ---------- Зимовий ---------- */
  function winter(g, w, h, t, gy) {
    g.fillStyle = lg(g, 0, h, [[0, '#1d2b6b'], [.55, '#5b7fd6'], [1, '#bfe3ff']]); g.fillRect(0, 0, w, h);
    // місяць і сяйво
    const mr = w * .07, mx = w * .8, my = h * .16;
    const glow = g.createRadialGradient(mx, my, mr * .5, mx, my, mr * 4); glow.addColorStop(0, 'rgba(255,250,220,.5)'); glow.addColorStop(1, 'rgba(255,250,220,0)');
    g.fillStyle = glow; g.fillRect(0, 0, w, h);
    g.fillStyle = '#fff8d8'; g.beginPath(); g.arc(mx, my, mr, 0, TAU); g.fill();
    // зірки
    for (let i = 0; i < 40; i++) { const a = .4 + .6 * Math.abs(Math.sin(t * 1.5 + i)); g.fillStyle = `rgba(255,255,255,${a * .8})`; g.fillRect(rnd(i) * w, rnd(i + 50) * h * .45, 2, 2); }
    // дальні замети
    g.fillStyle = '#d8ecff'; g.beginPath(); g.moveTo(0, gy - h * .1);
    for (let x = 0; x <= w; x += w / 12) g.lineTo(x, gy - h * .1 - Math.sin(x / w * 6 + 1) * h * .04);
    g.lineTo(w, h); g.lineTo(0, h); g.fill();
    // ялинки
    const tree = (x, y, s) => {
      g.fillStyle = '#5a3a1e'; g.fillRect(x - s * .08, y - s * .25, s * .16, s * .25);
      for (let k = 0; k < 3; k++) {
        const yy = y - s * .2 - k * s * .32, ww = s * (.62 - k * .14);
        g.fillStyle = '#1f7a4a'; g.beginPath(); g.moveTo(x - ww, yy); g.lineTo(x, yy - s * .55); g.lineTo(x + ww, yy); g.fill();
        g.fillStyle = '#ffffff'; g.beginPath(); g.moveTo(x - ww * .5, yy - s * .28); g.lineTo(x, yy - s * .55); g.lineTo(x + ww * .5, yy - s * .28); g.quadraticCurveTo(x, yy - s * .36, x - ww * .5, yy - s * .28); g.fill();
      }
    };
    [[.08, .95, .28], [.2, .9, .2], [.9, .97, .3], [.77, .9, .18], [.33, .86, .12], [.64, .85, .13]].forEach(([x, y, s]) => tree(w * x, gy - h * .1 + (y - .9) * h * .3 + h * .03, h * s));
    // передній замет
    g.fillStyle = lg(g, gy - h * .05, h, [[0, '#ffffff'], [1, '#cfe6ff']]);
    g.beginPath(); g.moveTo(0, gy - h * .02);
    for (let x = 0; x <= w; x += w / 10) g.lineTo(x, gy - h * .02 - Math.sin(x / w * 5) * h * .025);
    g.lineTo(w, h); g.lineTo(0, h); g.fill();
    // сніг
    for (let i = 0; i < 90; i++) {
      const sp = .04 + rnd(i + 9) * .06, sz = 1.5 + rnd(i + 3) * 3.5 * (w / 500);
      const y = ((rnd(i) + t * sp) % 1) * (h + 20) - 10, x = (rnd(i + 77) * w + Math.sin(t * .8 + i) * 18) % w;
      g.fillStyle = `rgba(255,255,255,${.55 + rnd(i + 5) * .45})`; g.beginPath(); g.arc(x, y, sz, 0, TAU); g.fill();
    }
  }

  /* ---------- Космічний ---------- */
  function space(g, w, h, t, gy) {
    g.fillStyle = lg(g, 0, h, [[0, '#0b0420'], [.6, '#2a0f55'], [1, '#4b1d7a']]); g.fillRect(0, 0, w, h);
    const neb = g.createRadialGradient(w * .25, h * .25, 0, w * .25, h * .25, w * .55); neb.addColorStop(0, 'rgba(190,80,255,.35)'); neb.addColorStop(1, 'rgba(190,80,255,0)');
    g.fillStyle = neb; g.fillRect(0, 0, w, h);
    for (let i = 0; i < 120; i++) { const a = .3 + .7 * Math.abs(Math.sin(t * (1 + rnd(i) * 2) + i)), s = rnd(i + 1) < .1 ? 3 : 1.6; g.fillStyle = `rgba(255,255,255,${a})`; g.fillRect(rnd(i + 2) * w, rnd(i + 3) * gy, s, s); }
    // планета з кільцем
    const px = w * .78, py = h * .2, pr = w * .09;
    g.fillStyle = lg(g, py - pr, py + pr, [[0, '#ff9ad5'], [1, '#7a3cff']]); g.beginPath(); g.arc(px, py, pr, 0, TAU); g.fill();
    g.strokeStyle = 'rgba(255,220,250,.8)'; g.lineWidth = pr * .12; g.beginPath(); g.ellipse(px, py, pr * 1.7, pr * .45, -.35, 0, TAU); g.stroke();
    // маленька Земля
    g.fillStyle = '#3aa0ff'; g.beginPath(); g.arc(w * .15, h * .14, w * .03, 0, TAU); g.fill();
    g.fillStyle = '#5fdc7a'; g.beginPath(); g.arc(w * .14, h * .135, w * .013, 0, TAU); g.fill();
    // падаюча зоря
    const k = (t * .25) % 1; if (k < .25) { const sx = w * (.1 + k * 3), sy = h * (.05 + k * 1.2); g.strokeStyle = 'rgba(255,255,255,.8)'; g.lineWidth = 2; g.beginPath(); g.moveTo(sx, sy); g.lineTo(sx - w * .08, sy - h * .04); g.stroke(); }
    // поверхня Місяця
    g.fillStyle = lg(g, gy - h * .08, h, [[0, '#8a7fb0'], [1, '#463a6e']]);
    g.beginPath(); g.moveTo(0, gy - h * .02); g.quadraticCurveTo(w / 2, gy - h * .12, w, gy - h * .02); g.lineTo(w, h); g.lineTo(0, h); g.fill();
    [[.15, .88, .09], [.42, .97, .06], [.82, .9, .11], [.62, .8, .05], [.28, .78, .04]].forEach(([x, y, r]) => {
      const cx = w * x, cy = gy + (y - .85) * h * .6 + h * .05, rr = w * r;
      g.fillStyle = 'rgba(40,25,80,.45)'; g.beginPath(); g.ellipse(cx, cy, rr, rr * .32, 0, 0, TAU); g.fill();
      g.strokeStyle = 'rgba(200,190,240,.5)'; g.lineWidth = 2; g.beginPath(); g.ellipse(cx, cy - 2, rr, rr * .32, 0, Math.PI, TAU); g.stroke();
    });
  }

  /* ---------- Пекельний ---------- */
  function flameEdge(g, w, h, t, side) {
    const n = 14;
    for (let layer = 0; layer < 3; layer++) {
      const col = ['#b3100a', '#ff4a12', '#ffc21a'][layer], depth = [.2, .14, .08][layer];
      g.fillStyle = col; g.beginPath();
      if (side === 'b') {
        g.moveTo(0, h);
        for (let i = 0; i <= n; i++) { const x = i / n * w, f = depth * h * (.6 + .5 * Math.sin(t * 4 + i * 1.7 + layer) + .3 * rnd(i + layer * 20)); g.lineTo(x, h - f); g.lineTo(x + w / n / 2, h - f * .45); }
        g.lineTo(w, h);
      } else {
        const X = side === 'l' ? 0 : w, d = side === 'l' ? 1 : -1;
        g.moveTo(X, h);
        for (let i = n; i >= 0; i--) { const y = i / n * h, f = depth * w * (.55 + .5 * Math.sin(t * 3.4 + i * 1.3 + layer * 2) + .3 * rnd(i + layer * 9)) * (.4 + .6 * i / n); g.lineTo(X + d * f, y); g.lineTo(X + d * f * .4, y - h / n / 2); }
        g.lineTo(X, 0);
      }
      g.closePath(); g.fill();
    }
  }
  function hell(g, w, h, t, gy) {
    g.fillStyle = '#07030a'; g.fillRect(0, 0, w, h);
    const r = g.createRadialGradient(w / 2, h, 0, w / 2, h, h * .9); r.addColorStop(0, `rgba(255,60,10,${.45 + .1 * Math.sin(t * 3)})`); r.addColorStop(1, 'rgba(120,0,0,0)');
    g.fillStyle = r; g.fillRect(0, 0, w, h);
    g.fillStyle = 'rgba(40,6,6,.9)'; g.beginPath(); g.ellipse(w / 2, gy + h * .03, w * .3, h * .05, 0, 0, TAU); g.fill();
    flameEdge(g, w, h, t, 'l'); flameEdge(g, w, h, t, 'r'); flameEdge(g, w, h, t, 'b');
    for (let i = 0; i < 40; i++) {
      const y = h - ((rnd(i) + t * (.08 + rnd(i + 4) * .1)) % 1) * h, x = rnd(i + 7) * w + Math.sin(t * 2 + i) * 12;
      g.fillStyle = `rgba(255,${120 + rnd(i) * 120 | 0},40,${y / h})`; g.fillRect(x, y, 3, 3);
    }
  }

  /* ---------- На уроці ---------- */
  function lesson(g, w, h, t, gy) {
    g.fillStyle = lg(g, 0, h, [[0, '#f3ead8'], [1, '#e6d8bc']]); g.fillRect(0, 0, w, h);
    // дошка
    const bx = w * .18, by = h * .08, bw = w * .64, bh = h * .32;
    g.fillStyle = '#8a5a2b'; g.fillRect(bx - 8, by - 8, bw + 16, bh + 16);
    g.fillStyle = '#245a3c'; g.fillRect(bx, by, bw, bh);
    g.fillStyle = 'rgba(255,255,255,.85)'; g.font = `700 ${Math.round(bh * .14)}px "JetBrains Mono", monospace`; g.textBaseline = 'top';
    g.fillText('print("Привіт!")', bx + bw * .06, by + bh * .14);
    g.fillText('for i in range(4):', bx + bw * .06, by + bh * .42);
    g.fillText('    t.forward(100)', bx + bw * .06, by + bh * .64);
    // вікно
    g.fillStyle = '#ffffff'; g.fillRect(w * .86, h * .1, w * .2, h * .36);
    g.fillStyle = '#9fd8ff'; g.fillRect(w * .875, h * .12, w * .17, h * .32);
    // стіна/підлога
    g.fillStyle = '#c9a77a'; g.fillRect(0, gy - h * .06, w, h);
    g.fillStyle = 'rgba(0,0,0,.08)'; for (let x = 0; x < w; x += w / 8) g.fillRect(x, gy - h * .06, 2, h);
  }
  function lessonFg(g, w, h, t, gy) {
    const top = gy - h * .06, dh = h * .05;
    // моноблок (екраном до нас, трохи збоку)
    const mx = w * .72, mw = w * .26, mh = mw * .62, my = top - mh - h * .05;
    g.fillStyle = '#c9ccd3'; g.fillRect(mx + mw * .44, top - h * .06, mw * .12, h * .06);
    g.fillStyle = '#d7dae0'; g.fillRect(mx + mw * .3, top - h * .012, mw * .4, h * .012);
    g.fillStyle = '#1b1d24'; g.beginPath(); g.roundRect ? g.roundRect(mx, my, mw, mh, 8) : g.rect(mx, my, mw, mh); g.fill();
    g.fillStyle = lg(g, my, my + mh, [[0, '#3a5ff0'], [1, '#2343c8']]); g.fillRect(mx + mw * .05, my + mh * .07, mw * .9, mh * .74);
    g.fillStyle = '#16161b'; g.fillRect(mx + mw * .36, my + mh * .3, mw * .28, mh * .26);
    g.fillStyle = '#fff'; g.font = `900 ${Math.round(mh * .17)}px Unbounded, Arial Black, sans-serif`; g.textBaseline = 'middle'; g.textAlign = 'center';
    g.fillText('in', mx + mw * .46, my + mh * .43); g.fillStyle = '#d3f75b'; g.fillText('4', mx + mw * .57, my + mh * .43); g.textAlign = 'left';
    g.fillStyle = '#b9bcc4'; g.fillRect(mx, my + mh * .84, mw, mh * .16);
    // клавіатура
    g.fillStyle = '#e8eaee'; g.fillRect(w * .58, top - h * .018, w * .14, h * .018);
    // парта
    g.fillStyle = lg(g, top, top + dh, [[0, '#d39a5c'], [1, '#a86e35']]); g.fillRect(-4, top, w + 8, dh);
    g.fillStyle = '#8a5a2b'; g.fillRect(-4, top + dh, w + 8, h * .025);
    g.fillStyle = lg(g, top + dh, h, [[0, '#9a6433'], [1, '#7a4c24']]); g.fillRect(w * .04, top + dh + h * .025, w * .92, h);
    g.strokeStyle = 'rgba(0,0,0,.12)'; g.lineWidth = 2;
    for (let i = 0; i < 4; i++) { g.beginPath(); g.moveTo(0, top + dh * (.25 + i * .2)); g.bezierCurveTo(w * .3, top + dh * (.15 + i * .2), w * .6, top + dh * (.35 + i * .2), w, top + dh * (.25 + i * .2)); g.stroke(); }
    // зошит
    g.fillStyle = '#fff'; g.save(); g.translate(w * .18, top + dh * .5); g.rotate(-.08); g.fillRect(-w * .07, -dh * .3, w * .14, dh * .6); g.restore();
  }

  /* ---------- Disco ---------- */
  function disco(g, w, h, t, gy) {
    const hue = (t * 60) % 360;
    g.fillStyle = lg(g, 0, h, [[0, `hsl(${hue},80%,22%)`], [1, `hsl(${(hue + 120) % 360},85%,35%)`]]); g.fillRect(0, 0, w, h);
    // промені прожекторів
    for (let i = 0; i < 6; i++) {
      const a = Math.sin(t * (1 + i * .23) + i) * .6, x = w * (.1 + i * .16), hh = (hue + i * 60) % 360;
      g.save(); g.translate(x, -10); g.rotate(a);
      const gr = g.createLinearGradient(0, 0, 0, h); gr.addColorStop(0, `hsla(${hh},100%,70%,.55)`); gr.addColorStop(1, `hsla(${hh},100%,60%,0)`);
      g.fillStyle = gr; g.beginPath(); g.moveTo(-6, 0); g.lineTo(6, 0); g.lineTo(w * .12, h * 1.1); g.lineTo(-w * .12, h * 1.1); g.fill(); g.restore();
    }
    // підлога з плитками
    const rows = 4, cols = 8, top = gy - h * .04;
    for (let r = 0; r < rows; r++) for (let c = 0; c < cols; c++) {
      const y0 = top + (h - top) * r / rows, y1 = top + (h - top) * (r + 1) / rows;
      const on = (Math.floor(t * 3) + r * 3 + c * 5) % 4;
      g.fillStyle = `hsl(${(hue + (r * cols + c) * 47) % 360},90%,${on ? 45 : 70}%)`;
      g.fillRect(c * w / cols + 1, y0 + 1, w / cols - 2, y1 - y0 - 2);
    }
    // дзеркальна куля
    const bx = w / 2, by = h * .12, br = w * .08;
    g.strokeStyle = '#ccc'; g.lineWidth = 2; g.beginPath(); g.moveTo(bx, 0); g.lineTo(bx, by - br); g.stroke();
    g.save(); g.beginPath(); g.arc(bx, by, br, 0, TAU); g.clip();
    const n = 8;
    for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) {
      const l = 50 + 40 * Math.abs(Math.sin(t * 4 + i * 1.3 + j * 2.1));
      g.fillStyle = `hsl(${(hue + i * 20) % 360},20%,${l}%)`;
      g.fillRect(bx - br + i * 2 * br / n, by - br + j * 2 * br / n, 2 * br / n - 1, 2 * br / n - 1);
    }
    g.restore();
    // відблиски
    for (let i = 0; i < 24; i++) {
      const a = t * .6 + i / 24 * TAU, rr = w * (.25 + rnd(i) * .4);
      const x = bx + Math.cos(a) * rr, y = by + Math.abs(Math.sin(a * 1.3 + i)) * h * .6, al = .4 + .6 * Math.abs(Math.sin(t * 5 + i));
      g.fillStyle = `rgba(255,255,255,${al})`; g.beginPath(); g.arc(x, y, 2.5, 0, TAU); g.fill();
    }
  }

  const LIST = {
    'bg-lesson': { name: 'На уроці', paint: lesson, fg: lessonFg, anim: false },
    'bg-winter': { name: 'Зимовий', paint: winter, anim: true },
    'bg-space': { name: 'Космічний', paint: space, anim: true },
    'bg-hell': { name: 'Пекельний', paint: hell, anim: true },
    'bg-disco': { name: 'Disco', paint: disco, anim: true }
  };
  const has = id => !!LIST[id];
  function paint(g, w, h, t, id, gy) { const b = LIST[id]; if (b) b.paint(g, w, h, t, gy == null ? h * .8 : gy); }
  function fg(g, w, h, t, id, gy) { const b = LIST[id]; if (b && b.fg) b.fg(g, w, h, t, gy == null ? h * .8 : gy); }
  const cache = new Map();
  function url(id, w, h, layer, gy) {
    const b = LIST[id]; if (!b || (layer === 'fg' && !b.fg)) return '';
    const key = [id, w, h, layer || 'bg', gy || ''].join('|');
    if (cache.has(key)) return cache.get(key);
    const c = document.createElement('canvas'); c.width = w; c.height = h;
    (layer === 'fg' ? fg : paint)(c.getContext('2d'), w, h, 1.7, id, gy);
    const u = c.toDataURL('image/png'); cache.set(key, u); return u;
  }
  /* Живий фон у контейнері зі сценою робота: шар позаду + шар попереду */
  function attach(el, id, gyK) {
    gyK = gyK || .8;
    const mk = cls => { const c = document.createElement('canvas'); c.className = 'bgl ' + cls; c.setAttribute('aria-hidden', 'true'); return c; };
    const back = mk('back'), front = mk('front');
    el.prepend(back); el.append(front);
    let cur = null, raf = 0, dead = false;
    const t0 = performance.now();
    const frame = () => {
      if (dead) return;
      const dpr = Math.min(window.devicePixelRatio || 1, 2), W = el.clientWidth, H = el.clientHeight;
      if (!W || !H) { raf = requestAnimationFrame(frame); return; }
      [back, front].forEach(c => { if (c.width !== Math.round(W * dpr) || c.height !== Math.round(H * dpr)) { c.width = Math.round(W * dpr); c.height = Math.round(H * dpr); } });
      const t = (performance.now() - t0) / 1000;
      const gb = back.getContext('2d'), gf = front.getContext('2d');
      gb.setTransform(dpr, 0, 0, dpr, 0, 0); gf.setTransform(dpr, 0, 0, dpr, 0, 0);
      gb.clearRect(0, 0, W, H); gf.clearRect(0, 0, W, H);
      if (cur) { paint(gb, W, H, t, cur, H * gyK); fg(gf, W, H, t, cur, H * gyK); }
      el.classList.toggle('hasbg', !!cur);
      if (cur && LIST[cur].anim && !matchMedia('(prefers-reduced-motion: reduce)').matches) raf = requestAnimationFrame(frame);
    };
    const set = id2 => { cur = has(id2) ? id2 : null; cancelAnimationFrame(raf); raf = requestAnimationFrame(frame); };
    const ro = new ResizeObserver(() => { cancelAnimationFrame(raf); raf = requestAnimationFrame(frame); }); ro.observe(el);
    set(id);
    return { set, destroy() { dead = true; cancelAnimationFrame(raf); ro.disconnect(); back.remove(); front.remove(); el.classList.remove('hasbg'); } };
  }

  window.In4Bg = { LIST, has, paint, fg, url, attach };
})();
