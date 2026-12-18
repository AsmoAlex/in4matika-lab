/* in4 — улюбленці-меми з GLB-моделей (MemePets V3). In4Pets.load() -> Promise; In4Pets.build(id) -> { root, tick(t) } */
(function () {
  const T = window.THREE;
  const LIST = {
    colgate: { name: 'Колгейт пес', file: 'ColgatePes-V3.glb' },
    burmalda: { name: 'Бурмалда', file: 'Burmalda-V3.glb' },
    kotost: { name: 'Котость', file: 'Kotost-V3.glb' },
    cheremsha: { name: 'Черемша', file: 'Cheremsha-V3.glb' },
    b: { name: 'Бь', file: 'SoftSign-V3.glb' }
  };
  const SCALE = 9, cache = {};
  const LINEAR = !/enc=srgb/.test(location.search); // як у робота: лінійний вивід, текстури без перетворення
  function load(onEach) {
    return Promise.all(Object.entries(LIST).map(([id, p]) => new Promise((res, rej) => new T.GLTFLoader().load(p.file, g => {
      g.scene.traverse(o => { if (!o.isMesh) return; o.castShadow = o.receiveShadow = true;
        (Array.isArray(o.material) ? o.material : [o.material]).forEach(m => { if (LINEAR && m.map) { m.map.encoding = T.LinearEncoding; m.needsUpdate = true; } }); });
      cache[id] = g; onEach && onEach(id); res();
    }, undefined, rej))));
  }
  function build(id) {
    const g = cache[id], root = new T.Group(), inner = g.scene.clone(true);
    inner.scale.setScalar(SCALE); root.add(inner);
    const mx = new T.AnimationMixer(inner); g.animations.forEach(a => mx.clipAction(a).play());
    let last = null, ph = Math.random() * 6;
    return { root, tick(t) { const dt = last == null ? 0 : Math.min(.1, Math.max(0, t - last)); last = t; mx.update(dt); inner.rotation.y = Math.sin(t * .6 + ph) * .06; } };
  }
  window.In4Pets = { LIST, load, build, LINEAR };
})();
