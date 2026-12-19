/* in4 — новини та дропи: поп-ап, картки, простий markdown. Самодостатній (стилі вбудовані).
   In4News.popup(a, {onMore, onClose, preview}) · In4News.card(a) · In4News.md(text) · In4News.url(a) */
(function () {
  const COLORS = { blue: ['#3a5ff0', '#fff'], lime: ['#d3f75b', '#16161b'], pink: ['#f2559b', '#fff'], vio: ['#9b7bf0', '#fff'], red: ['#ff5b3a', '#fff'], gold: ['#f5c032', '#16161b'], ink: ['#16161b', '#d3f75b'], mint: ['#3fd8a6', '#16161b'] };
  const KINDS = { drop: 'Новий дроп', update: 'Оновлення', news: 'Новина', event: 'Подія' };
  const e = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const col = c => COLORS[c] || COLORS.blue;
  const okUrl = u => /^(https:\/\/|\/|\.\/|\.\.\/)/.test(u) ? u : '#';
  const BASE = (window.IN4 && IN4.lessons) || 'https://in4matika.org.ua/';

  function inline(s) {
    return e(s)
      .replace(/\*\*(.+?)\*\*/g, '<b>$1</b>')
      .replace(/(^|[^*])\*(?!\s)(.+?)\*/g, '$1<i>$2</i>')
      .replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, (m, t, u) => `<a href="${e(okUrl(u.replace(/&amp;/g, '&')))}" target="_blank" rel="noopener">${t}</a>`);
  }
  // ## Заголовок · **жирний** · *курсив* · - пункт · [текст](https://…) · порожній рядок — новий абзац
  function md(text) {
    const out = []; let list = null, para = [];
    const flushP = () => { if (para.length) out.push('<p>' + para.map(inline).join('<br>') + '</p>'); para = []; };
    const flushL = () => { if (list) out.push('<ul>' + list.map(x => '<li>' + inline(x) + '</li>').join('') + '</ul>'); list = null; };
    String(text || '').replace(/\r/g, '').split('\n').forEach(line => {
      const l = line.trim();
      if (!l) { flushP(); flushL(); return; }
      let m;
      if ((m = l.match(/^#{1,3}\s+(.*)$/))) { flushP(); flushL(); out.push('<h3>' + inline(m[1]) + '</h3>'); return; }
      if ((m = l.match(/^[-•*]\s+(.*)$/))) { flushP(); (list = list || []).push(m[1]); return; }
      flushL(); para.push(l);
    });
    flushP(); flushL();
    return out.join('');
  }
  const url = a => a.link_url ? okUrl(a.link_url) : BASE + 'novyny.html?id=' + encodeURIComponent(a.id);
  const date = ts => ts ? new Date(ts).toLocaleDateString('uk-UA', { day: 'numeric', month: 'long' }) : 'чернетка';

  const CSS = `
.in4n-ov{position:fixed;inset:0;z-index:400;background:rgba(14,14,20,.62);display:grid;place-items:center;padding:16px;animation:in4nf .25s ease both}
.in4n-pop{position:relative;width:min(440px,100%);max-height:calc(100vh - 32px);overflow:auto;background:#fff;border-radius:28px;box-shadow:10px 10px 0 #16161b;animation:in4np .5s cubic-bezier(.3,1.5,.5,1) both;font-family:Manrope,system-ui,sans-serif;color:#16161b}
.in4n-hd{position:relative;min-height:150px;display:grid;place-items:center;overflow:hidden;border-radius:28px 28px 0 0}
.in4n-hd img{width:100%;aspect-ratio:16/9;object-fit:cover;display:block}
.in4n-hd .em{font-size:76px;line-height:1;filter:drop-shadow(0 6px 0 rgba(0,0,0,.18));animation:in4nb 2.4s ease-in-out infinite}
.in4n-hd .rays{position:absolute;inset:-40%;background:repeating-conic-gradient(rgba(255,255,255,.16) 0 10deg,transparent 10deg 20deg);animation:in4nr 30s linear infinite}
.in4n-kd{position:absolute;left:14px;top:14px;background:#16161b;color:#d3f75b;font:900 11px/1 Unbounded,'Arial Black',sans-serif;text-transform:uppercase;padding:7px 11px;border-radius:99px;letter-spacing:.02em}
.in4n-x{position:absolute;right:12px;top:12px;width:36px;height:36px;border-radius:50%;background:#fff;border:0;font-size:20px;font-weight:900;cursor:pointer;box-shadow:0 2px 0 #16161b;z-index:2}
.in4n-bd{padding:20px 22px 22px;display:grid;gap:10px}
.in4n-bd h2{margin:0;font:900 clamp(20px,5.4vw,26px)/1.05 Unbounded,'Arial Black',sans-serif;text-transform:uppercase;letter-spacing:-.02em}
.in4n-bd p{margin:0;font-weight:600;font-size:15px;line-height:1.5;opacity:.85}
.in4n-bt{display:flex;gap:8px;flex-wrap:wrap;margin-top:6px}
.in4n-bt a,.in4n-bt button{flex:1;display:inline-flex;justify-content:center;align-items:center;gap:6px;padding:13px 16px;border-radius:99px;font:800 15px Manrope,sans-serif;border:0;cursor:pointer;text-decoration:none;color:#16161b;background:#eef1ff;white-space:nowrap}
.in4n-bt .go{background:#d3f75b;box-shadow:0 4px 0 #16161b}
.in4n-bt .go:hover{transform:translateY(-1px)}
.in4n-card{display:grid;grid-template-columns:64px 1fr;gap:12px;align-items:center;background:#fff;border-radius:20px;padding:12px;text-decoration:none;color:#16161b;transition:transform .2s}
.in4n-card:hover{transform:translateY(-2px)}
.in4n-card .ic{width:64px;height:64px;border-radius:16px;display:grid;place-items:center;font-size:32px;overflow:hidden}
.in4n-card .ic img{width:100%;height:100%;object-fit:cover}
.in4n-card b{display:block;font:900 14px/1.15 Unbounded,'Arial Black',sans-serif;text-transform:uppercase}
.in4n-card small{display:block;font-size:13px;font-weight:600;opacity:.7;margin-top:3px;overflow:hidden;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical}
.in4n-card .k{font-size:11px;font-weight:800;opacity:.55;text-transform:uppercase;letter-spacing:.03em}
.in4n-card .new{display:inline-block;background:#f2559b;color:#fff;font-size:10px;font-weight:900;border-radius:99px;padding:2px 7px;margin-left:6px;vertical-align:2px}
.in4n-md h3{font:900 18px/1.15 Unbounded,'Arial Black',sans-serif;text-transform:uppercase;margin:22px 0 8px}
.in4n-md p{margin:0 0 12px;font-size:17px;line-height:1.6}
.in4n-md ul{margin:0 0 12px;padding-left:22px;font-size:17px;line-height:1.6}
.in4n-md a{color:#3a5ff0;font-weight:800}
@keyframes in4nf{from{opacity:0}}
@keyframes in4np{from{transform:scale(.7) translateY(30px);opacity:0}}
@keyframes in4nb{50%{transform:translateY(-6px) rotate(-4deg)}}
@keyframes in4nr{to{transform:rotate(360deg)}}
@media (prefers-reduced-motion:reduce){.in4n-ov,.in4n-pop,.in4n-hd .em,.in4n-hd .rays{animation:none}}`;
  function css() { if (!document.getElementById('in4n-css')) { const s = document.createElement('style'); s.id = 'in4n-css'; s.textContent = CSS; document.head.append(s); } }

  function head(a) {
    const [bg] = col(a.color);
    return `<div class="in4n-hd" style="background:${bg}">${a.cover ? `<img src="${e(a.cover)}" alt="">` : `<div class="rays"></div><span class="em">${e(a.emoji || '🚀')}</span>`}
      <span class="in4n-kd">${e(KINDS[a.kind] || 'Новина')}</span></div>`;
  }
  function popupHTML(a) {
    return `<div class="in4n-pop" role="dialog" aria-modal="true" aria-label="${e(a.title)}">
      <button class="in4n-x" data-x aria-label="Закрити">×</button>${head(a)}
      <div class="in4n-bd"><h2>${e(a.title)}</h2>${a.summary ? `<p>${e(a.summary)}</p>` : ''}
        <div class="in4n-bt"><a class="go" data-more href="${e(url(a))}">${e(a.cta || 'Детальніше')} →</a><button data-x>Пізніше</button></div></div></div>`;
  }
  function popup(a, o = {}) {
    css();
    const ov = document.createElement('div'); ov.className = 'in4n-ov'; ov.innerHTML = popupHTML(a);
    const close = () => { ov.remove(); removeEventListener('keydown', key); o.onClose && o.onClose(); };
    const key = ev => { if (ev.key === 'Escape') close(); };
    addEventListener('keydown', key);
    ov.addEventListener('mousedown', ev => { if (ev.target === ov) close(); });
    ov.querySelectorAll('[data-x]').forEach(b => b.onclick = close);
    const more = ov.querySelector('[data-more]');
    more.onclick = async ev => {
      if (o.preview) { ev.preventDefault(); return; }
      ev.preventDefault(); removeEventListener('keydown', key);
      try { o.onMore && await o.onMore(); } catch (x) {}
      location.href = more.href;
    };
    document.body.append(ov); setTimeout(() => more.focus(), 80);
    return close;
  }
  function card(a) {
    const [bg] = col(a.color);
    return `<a class="in4n-card" href="${e(url(a))}" data-news="${e(a.id)}"><span class="ic" style="background:${bg}">${a.cover ? `<img src="${e(a.cover)}" alt="">` : e(a.emoji || '🚀')}</span>
      <span><span class="k">${e(KINDS[a.kind] || 'Новина')} · ${e(date(a.published_at))}</span>${a.seen === false ? '<span class="new">NEW</span>' : ''}<b>${e(a.title)}</b>${a.summary ? `<small>${e(a.summary)}</small>` : ''}</span></a>`;
  }

  window.In4News = { popup, popupHTML, card, md, url, css, COLORS, KINDS, date };
})();
