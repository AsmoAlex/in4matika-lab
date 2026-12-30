/* in4 — улюбленці-меми: процедурні 3D-моделі (three.js r128).
   In4Pets.build(id) -> { root, tick(t) }   Земля y=0, обличчя дивиться на +z, висота ~10 */
(function () {
  const T = window.THREE;
  const INK = 0x16161b;
  const OUTL = new T.MeshBasicMaterial({ color: INK, side: T.BackSide });
  const mats = {};
  const M = (c, o) => { const k = c + JSON.stringify(o || {}); return mats[k] || (mats[k] = new T.MeshStandardMaterial(Object.assign({ color: c, roughness: .62 }, o || {}))); };
  const S = (r, w = 40, h = 28) => new T.SphereGeometry(r, w, h);

  function outline(m, w = .1) {
    if (!m.geometry.boundingSphere) m.geometry.computeBoundingSphere();
    const r = m.geometry.boundingSphere.radius, s = (m.scale.x + m.scale.y + m.scale.z) / 3;
    const o = new T.Mesh(m.geometry, OUTL); o.scale.setScalar(1 + w / Math.max(.05, r * s)); m.add(o); return o;
  }
  function add(par, geo, mat, p, s, ol = .1) {
    const m = new T.Mesh(geo, mat);
    if (p) m.position.set(p[0], p[1], p[2]);
    if (s) typeof s === 'number' ? m.scale.setScalar(s) : m.scale.set(s[0], s[1], s[2]);
    m.castShadow = true; m.receiveShadow = true; par.add(m);
    if (ol) outline(m, ol);
    return m;
  }
  /* пухнасті пучки на еліпсоїді: skip(nx,ny,nz) — де не ростити */
  function fluff(par, c, R, n, col, size, skip, ol = 0) {
    const g = S(1, 14, 10), mat = M(col, { roughness: .9 });
    const gold = Math.PI * (3 - Math.sqrt(5));
    for (let i = 0; i < n; i++) {
      const y = 1 - (i / (n - 1)) * 2, rad = Math.sqrt(1 - y * y), th = gold * i;
      const nx = Math.cos(th) * rad, nz = Math.sin(th) * rad, ny = y;
      if (ny < -.55 || (skip && skip(nx, ny, nz))) continue;
      const k = size * (.75 + Math.random() * .5);
      const m = add(par, g, mat, [c[0] + nx * R[0] * .9, c[1] + ny * R[1] * .9, c[2] + nz * R[2] * .9], [k, k * .8, k * .7], ol); m.lookAt(m.position.x + nx, m.position.y + ny, m.position.z + nz);
    }
  }
  /* густа шерсть: інстансовані пасма вздовж нормалей еліпсоїда */
  function hair(par, c, R, n, cols, len, thick, skip, droop = .35) {
    const geo = new T.ConeGeometry(thick, len, 5); geo.translate(0, len / 2, 0);
    const im = new T.InstancedMesh(geo, new T.MeshStandardMaterial({ roughness: 1 }), n); im.castShadow = true;
    const d = new T.Object3D(), col = new T.Color(), up = new T.Vector3(0, 1, 0); let k = 0;
    for (let i = 0; i < n * 3 && k < n; i++) {
      const v = new T.Vector3(Math.random() * 2 - 1, Math.random() * 2 - 1, Math.random() * 2 - 1); if (v.length() > 1 || v.length() < .1) continue; v.normalize();
      if (v.y < -.6 || (skip && skip(v.x, v.y, v.z))) continue;
      const nrm = new T.Vector3(v.x / R[0], v.y / R[1], v.z / R[2]).normalize();
      const dir = nrm.clone().add(new T.Vector3(0, -droop, 0)).normalize();
      d.position.set(c[0] + v.x * R[0] * .96, c[1] + v.y * R[1] * .96, c[2] + v.z * R[2] * .96);
      d.quaternion.setFromUnitVectors(up, dir); const sc = .7 + Math.random() * .6; d.scale.set(sc, sc, sc); d.updateMatrix();
      im.setMatrixAt(k, d.matrix); im.setColorAt(k, col.set(cols[Math.random() * cols.length | 0])); k++;
    }
    im.count = k; par.add(im); return im;
  }
  /* кольори вершин за функцією f(x,y,z)->hex */
  function paint(geo, sx, sy, sz, f) {
    const p = geo.attributes.position, cols = [], c = new T.Color();
    for (let i = 0; i < p.count; i++) { c.set(f(p.getX(i) * sx, p.getY(i) * sy, p.getZ(i) * sz)); cols.push(c.r, c.g, c.b); }
    geo.setAttribute('color', new T.Float32BufferAttribute(cols, 3)); return geo;
  }
  const blob = (x, y, z, cx, cy, cz, rx, ry, rz) => ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 + ((z - cz) / rz) ** 2 < 1;
  /* очне яблуко з бліком */
  function eye(par, p, r, iris, opt = {}) {
    const g = new T.Group(); g.position.set(p[0], p[1], p[2]); par.add(g);
    add(g, S(r), M(opt.white || '#fbfbf8', { roughness: .25 }), [0, 0, 0], null, opt.ol ?? .06);
    if (iris) {
      const ir = opt.ir || .62, pr = opt.pr || .32, lx = (opt.lx || 0) * r, ly = (opt.ly || 0) * r;
      const front = r * (.72 + .55 * ir) - r * .02;
      add(g, S(r * ir), M(iris, { roughness: .2 }), [lx, ly, r * .7 - r * .02], [1, 1, .55], 0);
      add(g, S(r * pr), M('#0b0b0d', { roughness: .15 }), [lx * 1.05, ly * 1.05, front - r * pr * .4 * .55], [1, 1, .4], 0);
      add(g, S(r * .13), new T.MeshBasicMaterial({ color: 0xffffff }), [lx - r * .25, ly + r * .28, front + r * .03], null, 0);
    }
    return g;
  }
  const lidSkin = (par, p, r, col, ang, rotZ = 0) => { // повіко: півсфера, що накриває верх ока
    const geo = new T.SphereGeometry(r * 1.06, 32, 16, 0, Math.PI * 2, 0, ang);
    const m = add(par, geo, M(col), p, null, 0); m.rotation.x = .25; m.rotation.z = rotZ; return m;
  };
  const arc = (par, R, tube, a, col, p, rot, ol = 0) => { const m = add(par, new T.TorusGeometry(R, tube, 10, 40, a), M(col), p, null, ol); if (rot) m.rotation.set(rot[0], rot[1], rot[2]); return m; };
  const textTex = (txt, w = 256, h = 128, font = '900 92px Arial Black, Arial', col = '#16161b') => {
    const c = document.createElement('canvas'); c.width = w; c.height = h; const g = c.getContext('2d');
    g.fillStyle = col; g.font = font; g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillText(txt, w / 2, h / 2 + 4);
    return new T.CanvasTexture(c);
  };
  const bend = (geo, k) => { const p = geo.attributes.position; for (let i = 0; i < p.count; i++) p.setZ(i, p.getZ(i) - k * p.getX(i) ** 2); p.needsUpdate = true; geo.computeVertexNormals(); return geo; };

  /* ================= 1. КОЛГЕЙТ ПЕС ================= */
  function colgate() {
    const root = new T.Group(), body = new T.Group(); root.add(body);
    const W = '#f4f0ea', BR = '#9a6440', BRd = '#6e4429', RED = '#e0253a';
    add(body, S(3.1), M(W), [0, 3.1, -.3], [1.2, 1.0, 1.05]);          // тулуб
    [-1, 1].forEach(s => {
      add(body, S(1.55), M(W), [s * 2.5, 1.45, -.6], [1, .95, 1.2]);   // задні лапи
      add(body, new T.CylinderGeometry(.75, .85, 3.2, 20), M(W), [s * 1.35, 1.7, 1.9]); // передні
      add(body, S(.95), M(W), [s * 1.4, .45, 2.35], [1, .55, 1.25]);   // ступні
    });
    const collar = add(body, new T.TorusGeometry(2.55, .38, 14, 48), M(RED, { roughness: .4 }), [0, 5.55, .25], null, .06);
    collar.rotation.x = Math.PI / 2 - .12;
    add(body, new T.CylinderGeometry(.42, .42, .14, 20), M('#ffc928', { metalness: .6, roughness: .3 }), [0, 4.95, 2.85], null, .05).rotation.x = Math.PI / 2 - .2;

    const head = new T.Group(); head.position.set(0, 8.3, .7); body.add(head);
    add(head, S(2.9), M(W), [0, 0, 0], [1.32, 1.0, 1.06]);
    add(head, S(1.9), M(W), [0, -1.9, 1.5], [1.75, .95, 1.0]);           // нижня щелепа (під усмішку)
    add(head, S(.95), M(BR), [0, 2.0, -1.4], [2.6, .7, 1.6], 0);          // руда «шапочка»
    [-1, 1].forEach(s => {                                                 // вуха-трояндочки
      const e = add(head, S(1.05), M(BR), [s * 3.15, 1.85, -.4], [1.1, .55, .9]); e.rotation.z = s * -.6;
      add(head, S(.6), M(BRd), [s * 3.3, 1.75, .05], [1, .35, .7], 0).rotation.z = s * -.6;
    });
    // зморшки на лобі
    [0, 1].forEach(k => arc(head, 1.15 - k * .25, .09, Math.PI * .9, '#d9cdbf', [0, 1.75 - k * .45, 2.62 - k * .12], [-.45, 0, Math.PI * .05]));
    // очі (трохи сумні, як у бульдога)
    [-1, 1].forEach(s => {
      eye(head, [s * 1.5, .75, 2.45], .52, '#4a2a17', { ir: .82, pr: .45 });
      lidSkin(head, [s * 1.5, .75, 2.45], .52, W, .62, s * .25);
    });
    // ніс і брили
    add(head, S(.62), M('#1d1a1a', { roughness: .3 }), [0, -.05, 3.45], [1.45, .85, .85]);
    [-1, 1].forEach(s => add(head, S(1.05), M(W), [s * .95, -.75, 3.0], [1, .8, .8]));
    add(head, new T.CylinderGeometry(.05, .05, .5, 6), M('#1d1a1a'), [0, -.55, 3.68], null, 0);

    // ===== ВЕЛИЧЕЗНА УСМІШКА =====
    const mouth = new T.Group(); mouth.position.set(0, -1.15, 3.45); head.add(mouth);
    const Wd = 3.35, up = x => .55 * (x / Wd) ** 2, lo = x => .55 - 2.75 * (1 - (x / Wd) ** 2), K = .12;
    const sh = new T.Shape(); sh.moveTo(-Wd, up(-Wd));
    for (let i = 1; i <= 40; i++) { const x = -Wd + 2 * Wd * i / 40; sh.lineTo(x, up(x)); }
    for (let i = 39; i >= 1; i--) { const x = -Wd + 2 * Wd * i / 40; sh.lineTo(x, lo(x)); }
    const inner = new T.ShapeGeometry(sh, 24); const ip = inner.attributes.position; for (let i = 0; i < ip.count; i++) ip.setZ(i, -.12);
    add(mouth, bend(inner, K), M('#5a0a14', { side: T.DoubleSide }), null, null, 0);
    const tooth = S(1, 20, 14), tm = M('#fffdf7', { roughness: .18, emissive: '#fff8e8', emissiveIntensity: .12 });
    const row = (n, top) => { for (let i = 0; i < n; i++) {
      const x = -Wd * .86 + (2 * Wd * .86) * (i + .5) / n, gap = up(x) - lo(x), tw = Wd * .86 * 2 / n * .47;
      const h = Math.min(top ? .62 : .5, gap * (top ? .34 : .28)), y = top ? up(x) - h - .04 : lo(x) + h + .04;
      add(mouth, tooth, tm, [x, y, .1 - K * x * x], [tw, h, .32], .035);
    } };
    row(10, true); row(10, false);
    const lipPts = []; for (let i = 0; i <= 30; i++) { const x = -Wd + 2 * Wd * i / 30; lipPts.push(new T.Vector3(x, up(x) + .06, .12 - K * x * x)); }
    for (let i = 29; i >= 1; i--) { const x = -Wd + 2 * Wd * i / 30; lipPts.push(new T.Vector3(x, lo(x) - .06, .12 - K * x * x)); }
    add(mouth, new T.TubeGeometry(new T.CatmullRomCurve3(lipPts, true), 160, .3, 10, true), M(RED, { roughness: .3 }), null, null, .05);
    // блиск «дзинь»
    const star = new T.Mesh(new T.OctahedronGeometry(.55, 0), new T.MeshBasicMaterial({ color: 0xffffff }));
    star.scale.set(.35, 1.4, .35); star.position.set(-1.2, up(-1.2) - .3, .7); mouth.add(star);
    const star2 = star.clone(); star2.scale.set(1.2, .32, .32); mouth.add(star2); star2.position.copy(star.position);
    // тюбик без логотипу
    const tube = new T.Group(); tube.position.set(4.6, .55, 2.6); tube.rotation.y = -.6; root.add(tube);
    const tb = add(tube, new T.CylinderGeometry(.55, .55, 3.4, 24), M(RED, { roughness: .35 }), null, null, .06); tb.rotation.z = Math.PI / 2;
    const band = add(tube, new T.CylinderGeometry(.565, .565, 1.1, 24), M('#ffffff'), [.5, 0, 0], null, 0); band.rotation.z = Math.PI / 2;
    const cap = add(tube, new T.CylinderGeometry(.35, .4, .6, 20), M('#ffffff'), [-2, 0, 0], null, .05); cap.rotation.z = Math.PI / 2;
    add(tube, new T.BoxGeometry(.25, .3, 1.25), M(RED), [1.8, 0, 0], null, .04);
    return { root, tick(t) { body.scale.y = 1 + Math.sin(t * 2) * .012; head.rotation.z = Math.sin(t * 1.3) * .04;
      const k = .6 + Math.max(0, Math.sin(t * 2.6)) * .9; star.scale.set(.35 * k, 1.4 * k, .35 * k); star2.scale.set(1.2 * k, .32 * k, .32 * k); star.rotation.y = star2.rotation.y = t; } };
  }

  /* ================= 2. БУРМАЛДА ================= */
  function burmalda() {
    const root = new T.Group(), body = new T.Group(); root.add(body);
    const W = '#f7f5f1', SK = '#ecbf9f', SKd = '#d9a07e';
    const C = [0, 4.7, 0], R = [5.2, 4.7, 4.8];
    add(body, S(1), M(W, { roughness: .95 }), C, R);
    const faceN = [0, .45, .89]; // напрямок обличчя
    fluff(body, C, R, 420, '#ffffff', .75, (x, y, z) => (x * faceN[0] + y * faceN[1] + z * faceN[2]) > .9);
    // лапки
    [[-1.7, 3.9], [1.7, 3.9], [-3.4, 2.6], [3.4, 2.6]].forEach(([x, z]) => add(body, S(.9), M(W), [x, .4, z], [1, .5, 1.35]));
    // вуха
    const ears = [];
    [-1, 1].forEach(s => {
      const g = new T.Group(); g.position.set(s * 1.25, 9.0, -.4); g.rotation.z = s * -.12; g.rotation.x = -.08; body.add(g); ears.push(g);
      add(g, S(1), M(W), [0, 2.6, 0], [.85, 2.75, .48]);
      add(g, S(1), M('#f4a3b4'), [0, 2.55, .28], [.5, 2.2, .25], 0);
    });
    // людське обличчя (маленьке, на величезному тілі)
    const face = new T.Group(); face.position.set(0, 6.85, 4.0); face.scale.setScalar(1.25); body.add(face);
    add(face, S(1), M(SK, { roughness: .55 }), [0, 0, 0], [1.75, 2.0, .75]);
    add(face, new T.SphereGeometry(1, 32, 12, 0, Math.PI * 2, 0, 1.0), M('#5a3d29', { roughness: .9 }), [0, .32, .02], [1.78, 1.85, .78], 0); // коротка зачіска
    add(face, S(1), M(SK, { roughness: .55 }), [0, -1.45, .05], [1.15, .62, .55], .06); // друге підборіддя
    [-1, 1].forEach(s => {
      add(face, S(.55), M('#f2a99a', { transparent: true, opacity: .55 }), [s * .95, -.45, .55], [1, .7, .3], 0); // щічки
      eye(face, [s * .64, .42, .68], .3, '#4b3523', { ir: .72, pr: .4, ol: .03 });
      lidSkin(face, [s * .64, .42, .68], .3, SK, .6, s * .1);                                   // трохи прикриті повіки
      const br = add(face, new T.BoxGeometry(.6, .1, .12), M('#7a5233'), [s * .62, .92, .66], null, 0); br.rotation.z = s * -.1;
    });
    add(face, S(.3), M(SKd), [0, .05, .8], [1, 1.1, .9], .03);                       // ніс
    [-1, 1].forEach(s => add(face, S(.12), M('#a8684e'), [s * .14, -.12, .92], [1, .6, .5], 0));
    // самовдоволена усмішка-лінія з асиметрією
    const sm = arc(face, .55, .055, Math.PI * .7, '#9a4f43', [.05, -.35, .7], [0, 0, Math.PI * 1.15]);
    add(face, S(.08), M('#9a4f43'), [.55, -.47 + .17, .7], null, 0);
    return { root, tick(t) { body.scale.set(1 + Math.sin(t * 1.6) * .015, 1 - Math.sin(t * 1.6) * .015, 1);
      ears.forEach((e, k) => e.rotation.z = (k ? -1 : 1) * (.12 + Math.sin(t * 1.4 + k) * .06)); } };
  }

  /* ================= 3. КОТОСТЬ ================= */
  function kotost() {
    const root = new T.Group(), body = new T.Group(); root.add(body);
    const BK = '#1d1b1a', OR = '#d9883c', WH = '#f6f2ec';
    const R = [4.4, 4.5, 4.1], C = [0, 4.5, 0];
    const geo = paint(S(1, 128, 96), R[0], R[1], R[2], (x, y, z) => {
      if (blob(x, y, z, -1.7, 2.2, 3.0, 1.9, 1.3, 2.2) || blob(x, y, z, 1.7, 2.2, 3.0, 1.9, 1.3, 2.2)) return BK;   // маска навколо очей
      if (y > 3.2 && Math.abs(x) > .45) return BK;                                                                  // тім'я
      if (y > 3.5) return BK;
      if (blob(x, y, z, 0, -.05, 3.9, .75, .55, .9)) return OR;                                                    // руде підборіддя
      if (blob(x, y, z, -4.3, -.4, .9, 1.8, 2.6, 3.4) || blob(x, y, z, 4.3, -.4, .9, 1.8, 2.6, 3.4)) return OR;    // руді боки
      if (blob(x, y, z, -3.6, 1.6, -2.2, 2.2, 1.8, 2.4) || blob(x, y, z, 3.4, 1.2, -2.6, 2.2, 1.8, 2.4)) return BK; // чорні плями на спині
      if (blob(x, y, z, 0, .6, -4.2, 2.6, 2.4, 1.6)) return OR;
      return WH;
    });
    add(body, geo, new T.MeshStandardMaterial({ vertexColors: true, roughness: .85 }), C, R);
    // вушка
    [-1, 1].forEach(s => {
      const e = add(body, new T.ConeGeometry(.95, 1.6, 4), M(BK), [s * 1.9, 8.55, .3]); e.rotation.z = s * -.35; e.rotation.y = Math.PI / 4;
      const i = add(body, new T.ConeGeometry(.55, 1.0, 4), M('#e9a0a8'), [s * 1.85, 8.45, .62], null, 0); i.rotation.z = s * -.35; i.rotation.y = Math.PI / 4;
    });
    // ВЕЛИКІ ВИТРІЩЕНІ ОЧІ
    const eyes = [];
    [-1, 1].forEach(s => {
      const g = new T.Group(); g.position.set(s * 1.62, 6.55, 3.55); body.add(g); eyes.push(g);
      add(g, S(1.0), M('#141110', { roughness: .15 }), [0, 0, 0], [1, 1, .55], 0);
      add(g, new T.TorusGeometry(.98, .13, 10, 40), M('#fbfaf6', { roughness: .3 }), [0, 0, .18], null, .03);
      add(g, S(.2), new T.MeshBasicMaterial({ color: 0xffffff }), [-.32, .35, .55], null, 0);
      add(g, S(.09), new T.MeshBasicMaterial({ color: 0xffffff }), [.28, -.25, .55], null, 0);
    });
    add(body, S(.3), M('#b57663'), [0, 5.25, 4.3], [1.2, .8, .7], .03);                         // ніс
    arc(body, .22, .05, Math.PI, '#5a3a30', [-.22, 4.85, 4.33], [0, 0, Math.PI]);               // ротик «w»
    arc(body, .22, .05, Math.PI, '#5a3a30', [.22, 4.85, 4.33], [0, 0, Math.PI]);
    [-1, 1].forEach(s => [0, 1, 2].forEach(k => { const w = add(body, new T.CylinderGeometry(.025, .025, 2.4, 5), M('#f0ece4'), [s * 2.1, 5.05 + (k - 1) * .25, 3.85], null, 0); w.rotation.z = Math.PI / 2 + s * (k - 1) * .12; w.rotation.y = s * .35; }));
    [-1, 1].forEach(s => add(body, S(.85), M(WH), [s * 1.5, .45, 3.4], [1, .55, 1.1]));        // лапки
    let blinkAt = 2;
    return { root, tick(t) { body.scale.y = 1 + Math.sin(t * 2.2) * .018;
      const b = (t % 4.5) > 4.35; eyes.forEach(e => e.scale.y = b ? .12 : 1); body.rotation.z = Math.sin(t * .9) * .03; } };
  }

  /* ================= 4. ЧЕРЕМША ================= */
  function cheremsha() {
    const root = new T.Group(), body = new T.Group(); root.add(body);
    const FUR = '#9d8e82', FURl = '#b3a598', LION = '#a27c56', LIONl = '#dcc8aa', MANE = '#9c8670';
    const C = [0, 3.4, -.6], R = [4.1, 3.4, 4.4];
    add(body, S(1), M(FUR, { roughness: .95 }), C, R);
    hair(body, C, R, 3000, [FUR, FURl, '#8a7b70', '#a99a8c'], .85, .26, (x, y, z) => z > .6 && y > .15);
    [-1, 1].forEach(s => add(body, S(.85), M(FURl), [s * 1.8, .35, 3.2], [1, .5, 1.4]));
    const head = new T.Group(); head.position.set(0, 7.3, 1.6); body.add(head);
    // грива: шипасті пасма навколо голови
    add(head, S(1), M(MANE, { roughness: 1 }), [0, -.1, -.9], [3.3, 3.4, 2.0], 0);
    hair(head, [0, -.1, -.9], [3.3, 3.4, 2.0], 1500, [MANE, FURl, '#8d7862', '#a8947c'], 1.05, .26, (x, y, z) => z > .55, .15);
    add(head, S(2.65), M(LION, { roughness: .8 }), [0, 0, 0], [1.1, 1.08, .92]);
    // вуха кролика — довгі
    const ears = [];
    [-1, 1].forEach(s => { const g = new T.Group(); g.position.set(s * 1.1, 2.2, -.6); g.rotation.z = s * -.1; head.add(g); ears.push(g);
      add(g, S(1), M(FUR), [0, 2.9, 0], [.82, 3.0, .42]); add(g, S(1), M('#cf9f8a'), [0, 2.8, .25], [.45, 2.4, .22], 0); });
    // морда лева
    add(head, S(1), M(LIONl), [0, -.2, 2.25], [.5, 1.25, .5], 0);                                 // перенісся
    [-1, 1].forEach(s => add(head, S(.85), M(LIONl), [s * .6, -1.15, 2.2], [1, .85, .8]));       // подушечки вусів
    add(head, S(.8), M('#f2ede4'), [0, -1.95, 1.85], [1, .7, .8]);                               // біле підборіддя
    add(head, S(.55), M('#3a2a22', { roughness: .4 }), [0, -.45, 2.95], [1.25, .75, .6], .04);  // ніс
    add(head, new T.BoxGeometry(.07, .6, .07), M('#3a2a22'), [0, -1.05, 2.95], null, 0);
    [-1, 1].forEach(s => {
      eye(head, [s * 1.0, .55, 2.05], .42, '#c98f2c', { ir: .82, pr: .38, white: '#efe2c4' });
      const lid = lidSkin(head, [s * 1.0, .55, 2.05], .42, LION, 1.15, s * -.3);                   // важкі повіки — суворий погляд
      const brow = add(head, S(1), M('#8e6a48'), [s * 1.05, 1.15, 2.05], [.75, .22, .35], .03); brow.rotation.z = s * .3;
      add(head, new T.TorusGeometry(.43, .05, 6, 30), M('#2a1d16'), [s * 1.0, .55, 2.12], null, 0);  // «підводка» очей
      [0, 1, 2].forEach(k => add(head, S(.06), M('#3a2a22'), [s * (.45 + k * .22), -1.15 + (k % 2) * .12, 2.85], null, 0));
    });
    return { root, tick(t) { body.scale.y = 1 + Math.sin(t * 1.8) * .014; ears.forEach((e, k) => e.rotation.z = (k ? 1 : -1) * (-.1 + Math.sin(t * 1.2 + k * 2) * .05)); head.rotation.y = Math.sin(t * .5) * .06; } };
  }

  /* ================= 5. БЬ ================= */
  function b() {
    const root = new T.Group(), body = new T.Group(); root.add(body);
    const P = '#efb3a3', Pd = '#d98f80';
    // кільце на землі + шия вгору
    const ring = [];
    for (let i = 0; i <= 14; i++) { const a = i / 14 * Math.PI * 1.7 + 1.2; ring.push(new T.Vector3(Math.cos(a) * 2.6, .85, Math.sin(a) * 2.6 - .4)); }
    add(body, new T.TubeGeometry(new T.CatmullRomCurve3(ring), 80, .85, 18), M(P, { roughness: .45 }));
    add(body, S(.85), M(P), [ring[0].x, .85, ring[0].z]);
    const neck = new T.Group(); neck.position.set(ring[14].x, .85, ring[14].z); body.add(neck);
    const nPts = [new T.Vector3(0, 0, 0), new T.Vector3(.3, 2.4, .5), new T.Vector3(-.3, 4.8, .2), new T.Vector3(0, 6.6, .4)];
    const curve = new T.CatmullRomCurve3(nPts);
    add(neck, new T.TubeGeometry(curve, 60, 1.0, 20), M(P, { roughness: .45 }));
    add(neck, S(1.0), M(P), [0, 0, 0]);
    const head = new T.Group(); head.position.set(0, 7.6, .5); neck.add(head);
    add(head, S(1.95), M(P, { roughness: .45 }), [0, 0, 0], [1.15, 1.0, 1.0]);
    add(head, S(1.2), M(P), [0, -.75, 1.1], [1.25, .85, 1.0]);                      // носяра
    // кумедні очі навикат, дивляться в різні боки
    eye(head, [-.85, .55, 1.55], .72, '#3b2a20', { ir: .62, pr: .5, lx: -.14, ly: .05, ol: .07 });
    eye(head, [.9, .65, 1.5], .78, '#3b2a20', { ir: .62, pr: .5, lx: .2, ly: -.08, ol: .07 });
    [-1, 1].forEach(s => add(head, S(.17), M('#5b2f2a'), [s * .5, -.85, 2.25], [1, .7, .6], 0));  // ніздрі
    add(head, S(.28), M('#4a1c1c'), [0, -1.5, 1.95], [1.3, .8, .6], 0);               // ротик «о»
    [-1, 1].forEach(s => add(head, S(.42), M('#f3928a', { transparent: true, opacity: .6 }), [s * 1.5, -.55, 1.3], [1, .7, .4], 0));
    // напис «бь»
    const lab = new T.Mesh(bend(new T.PlaneGeometry(2.3, 1.15, 16, 2), .24), new T.MeshBasicMaterial({ map: textTex('бь'), transparent: true }));
    lab.position.set(-.15, 4.0, 1.45); lab.rotation.x = -.08; neck.add(lab);
    return { root, tick(t) { neck.rotation.z = Math.sin(t * 2.1) * .07; neck.rotation.x = Math.sin(t * 1.5) * .05; head.rotation.z = Math.sin(t * 3.2) * .09; head.rotation.y = Math.sin(t * 1.1) * .15; } };
  }

  /* ================= 6. СМАЙЛ: звичайний жовтий смайлик з ручками й ніжками ================= */
  function smile() {
    const root = new T.Group(), body = new T.Group(); root.add(body);
    const R = 4.1, ball = new T.Group(); ball.position.y = 5.3; body.add(ball);
    add(ball, S(R, 64, 48), M('#ffd21f', { roughness: .32 }), [0, 0, 0], null, .12);
    const on = (a, b, r = R) => new T.Vector3(Math.sin(a) * Math.cos(b) * r, Math.sin(b) * r, Math.cos(a) * Math.cos(b) * r); // точка на кулі
    const put = (m, a, b) => { m.rotation.order = 'YXZ'; m.rotation.set(-b, a, 0); return m; };
    // очі
    const eyes = [-1, 1].map(s => { const g = new T.Group(), a = s * .33, b = .3; g.position.copy(on(a, b, R - .04)); put(g, a, b); ball.add(g);
      add(g, S(1), M(INK, { roughness: .12 }), [0, 0, 0], [.46, .78, .2], 0);
      add(g, S(1, 14, 10), new T.MeshBasicMaterial({ color: 0xffffff }), [-.13, .34, .15], [.15, .2, .08], 0); return g; });
    // усмішка: трубка по поверхні кулі
    const pts = []; for (let i = 0; i <= 28; i++) { const u = i / 14 - 1; pts.push(on(u * .6, -.36 + .3 * u * u, R + .02)); }
    const ink = M(INK, { roughness: .3 }), mouth = add(ball, new T.TubeGeometry(new T.CatmullRomCurve3(pts), 60, .17, 12), ink, null, null, 0);
    [pts[0], pts[28]].forEach(v => add(ball, S(.24, 16, 12), ink, [v.x, v.y, v.z], null, 0));
    // рум'янець
    [-1, 1].forEach(s => { const a = s * .74, b = .02; put(add(ball, S(1, 20, 14), M('#ff9a4a', { transparent: true, opacity: .55 }), on(a, b, R - .06).toArray(), [.62, .42, .14], 0), a, b).castShadow = false; });
    // ручки в рукавичках
    const arms = [-1, 1].map(s => { const g = new T.Group(); g.position.set(s * 3.85, 4.7, .5); body.add(g);
      const c = add(g, new T.CylinderGeometry(.24, .24, 1.5, 12), M('#e6ab00'), [s * .5, -.35, 0], null, .06); c.rotation.z = s * 1.0;
      add(g, S(.68, 24, 18), M('#ffffff', { roughness: .5 }), [s * 1.2, -.85, .05], [1, 1.05, .9], .08); add(g, S(.27, 14, 10), M('#ffffff', { roughness: .5 }), [s * .86, -.5, .45], null, .06); return g; });
    // ніжки й кросівки
    [-1, 1].forEach(s => { add(body, new T.CylinderGeometry(.28, .28, 1.6, 12), M('#e6ab00'), [s * 1.35, 1.35, 0], null, .06);
      add(root, S(1, 28, 18), M('#3a5ff0', { roughness: .4 }), [s * 1.45, .62, .4], [.95, .6, 1.35], .08); add(root, new T.CylinderGeometry(1, 1, .28, 28), M('#ffffff'), [s * 1.45, .14, .4], [1, 1, 1.4], .06); add(root, S(.2, 12, 8), M('#d3f75b'), [s * 1.45, 1.13, .85], [2, .7, 1], 0); });
    return { root, tick(t) {
      const c = t % 6, j = c > 4.6 && c < 5.4 ? Math.sin((c - 4.6) / .8 * Math.PI) : 0, w = Math.sin(t * 2.2);
      body.position.y = j * 1.3; root.scale.y = 1 + w * .012; ball.rotation.z = w * .05; ball.rotation.y = Math.sin(t * .8) * .14; ball.scale.set(1 + w * .01 - j * .03, 1 - w * .012 + j * .05, 1 + w * .01 - j * .03);
      const bl = t % 3.4 > 3.24 ? .12 : 1, wink = c > 2.3 && c < 2.9 ? .12 : bl; eyes[0].scale.y = bl; eyes[1].scale.y = wink;
      arms[0].rotation.z = -.1 - j * 1.1 + w * .08; arms[1].rotation.z = (c > 1.6 && c < 3.4 ? 1.35 + Math.sin(t * 11) * .25 : .1) + j * 1.1 - w * .08; } };
  }

  const LIST = {
    colgate: { name: 'Колгейт пес', make: colgate },
    burmalda: { name: 'Бурмалда', make: burmalda },
    kotost: { name: 'Котость', make: kotost },
    cheremsha: { name: 'Черемша', make: cheremsha },
    b: { name: 'Бь', make: b },
    smile: { name: 'Смайл', make: smile }
  };
  window.In4Pets = { LIST, build: id => LIST[id].make() };
})();
