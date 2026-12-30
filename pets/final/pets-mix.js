/* in4 — улюбленці-меми: мішана лінійка. GLB-моделі + моделі кодом (pets.js).
   In4Pets.load() -> Promise; In4Pets.build(id) -> { root, tick(t) } */
(function () {
  const T = window.THREE, CODE = window.In4Pets; // процедурні моделі з pets.js
  const LIST = {
    colgate: { name: 'Колгейт пес', code: 'colgate' },
    burmalda: { name: 'Бурмалда', file: 'Burmalda-V3.glb' },
    kotost: { name: 'Котость', file: 'Calico.glb' },
    cheremsha: { name: 'Черемша', file: 'Cheremsha.glb' },
    b: { name: 'Бь', code: 'b' },
    smile: { name: 'Смайл', code: 'smile' }
  };
  const SCALE = 9, cache = {};
  function load(onEach) {
    return Promise.all(Object.entries(LIST).map(([id, p]) => p.code ? Promise.resolve(onEach && onEach(id)) : new Promise((res, rej) => new T.GLTFLoader().load(p.file, g => {
      g.scene.traverse(o => { if (!o.isMesh) return; o.castShadow = o.receiveShadow = true;
        (Array.isArray(o.material) ? o.material : [o.material]).forEach(m => { if (m.map) { m.map.encoding = T.LinearEncoding; m.needsUpdate = true; } }); });
      cache[id] = g; onEach && onEach(id); res();
    }, undefined, rej))));
  }
  function build(id) {
    const p = LIST[id];
    if (p.code) return CODE.build(p.code);
    const g = cache[id], root = new T.Group(), inner = g.scene.clone(true);
    inner.scale.setScalar(SCALE); root.add(inner);
    const mx = new T.AnimationMixer(inner); g.animations.forEach(a => mx.clipAction(a).play());
    let last = null, ph = Math.random() * 6;
    return { root, tick(t) { const dt = last == null ? 0 : Math.min(.1, Math.max(0, t - last)); last = t; mx.update(dt); inner.rotation.y = Math.sin(t * .6 + ph) * .06; } };
  }
  window.In4Pets = { LIST, load, build };
})();
