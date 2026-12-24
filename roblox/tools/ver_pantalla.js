// Dibuja con el navegador los volcados de pruebas/ver_pantallas.luau (vista aproximada, no es Roblox).
//   node tools/ver_pantalla.js carpeta [escala]     -> un .png por cada .json
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const [, , carpeta, escala, filtro] = process.argv;
const three = process.env.THREE; // ruta a three.module.min.js
if (!three) throw new Error('Falta la variable THREE con la ruta de three.module.min.js');
(async () => {
  const nav = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  for (const f of fs.readdirSync(carpeta).filter(f => f.endsWith('.json') && f.includes(filtro || ''))) {
    const d = JSON.parse(fs.readFileSync(path.join(carpeta, f)));
    const pag = await nav.newPage({ viewport: { width: d.w, height: d.h }, deviceScaleFactor: +(escala || 1) });
    pag.on('console', m => m.text().includes('GL Driver') || console.log(m.text())); pag.on('pageerror', e => console.log(String(e)));
    await pag.route('http://local/**', r => {
      const u = new URL(r.request().url()).pathname;
      if (u === '/three.js') return r.fulfill({ contentType: 'text/javascript', body: fs.readFileSync(three) });
      r.fulfill({ contentType: 'text/html', body: '<meta charset=utf8><body style="margin:0;overflow:hidden;background:#8fc4e8"></body>' });
    });
    await pag.goto('http://local/');
    await pag.evaluate(async d => {
      const T = await import('http://local/three.js');
      const ren = new T.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true, alpha: true });
      ren.setPixelRatio(devicePixelRatio);
      const geo = { caja: new T.BoxGeometry(1, 1, 1), bola: new T.SphereGeometry(.5, 20, 14), cilindro: new T.CylinderGeometry(.5, .5, 1, 24).rotateZ(Math.PI / 2) };
      const col = k => new T.Color().setRGB(k[0], k[1], k[2], T.SRGBColorSpace);
      const matriz = c => new T.Matrix4().set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1);
      const dibujar = (piezas, cam, w, h, sombras) => {
        const e = new T.Scene(), mats = {};
        for (const p of piezas) {
          const m = mats[p.k + p.a + p.m] ||= p.m === 'Neon' ? new T.MeshBasicMaterial({ color: col(p.k), transparent: p.a < 1, opacity: p.a, depthWrite: p.a === 1 })
            : new T.MeshStandardMaterial({ color: col(p.k), roughness: .75, transparent: p.a < 1, opacity: p.a, depthWrite: p.a === 1 });
          const o = new T.Mesh(geo[p.f] || geo.caja, m);
          o.matrix.copy(matriz(p.c)).scale(new T.Vector3(...p.t)); o.matrixAutoUpdate = false; o.castShadow = p.s && p.a === 1; o.receiveShadow = true; e.add(o);
        }
        const c = new T.PerspectiveCamera(cam.fov, w / h, .5, 3000);
        matriz(cam.c).decompose(c.position, c.quaternion, new T.Vector3()); c.updateMatrixWorld(true);
        e.add(new T.HemisphereLight(0xffffff, 0xb0a0a0, 1.7));
        const s = new T.DirectionalLight(0xfff0d8, 2.2); s.position.set(sombras ? 40 : -5, sombras ? 70 : 9, sombras ? -30 : -9); e.add(s);
        if (sombras) { s.castShadow = true; s.shadow.mapSize.set(4096, 4096); Object.assign(s.shadow.camera, { left: -70, right: 70, top: 70, bottom: -70, far: 220 }); s.shadow.normalBias = .05; }
        ren.shadowMap.enabled = true; ren.setSize(w, h); ren.render(e, c);
        const i = new Image(); i.src = ren.domElement.toDataURL(); i.style.cssText = 'position:absolute;inset:0;width:100%;height:100%;border-radius:inherit';
        return [i, c];
      };
      const rgba = (k, a = 1) => `rgba(${k.map(x => Math.round(x * 255))},${a})`;
      const vistas = [];
      const crear = (n, padre, modo) => {
        const o = document.createElement('div'), s = o.style; s.boxSizing = 'border-box'; s.zIndex = n.z;
        if (n.tam) {
          const [sx, ox, sy, oy] = n.tam, ax = n.auto === 'X' || n.auto === 'XY', ay = n.auto === 'Y' || n.auto === 'XY';
          s.width = ax ? 'max-content' : sx ? `calc(${sx * 100}% + ${ox}px)` : ox + 'px'; s.height = ay ? 'max-content' : sy ? `calc(${sy * 100}% + ${oy}px)` : oy + 'px';
          if (ax) s.minWidth = ox + 'px'; if (ay) s.minHeight = oy + 'px';
        }
        if (modo) { s.position = 'relative'; s.flexShrink = 0; s.order = n.orden + 1; if (modo === 'rejilla') s.width = s.height = '100%'; }
        else if (n.pos) { s.position = 'absolute'; s.left = `calc(${n.pos[0] * 100}% + ${n.pos[1]}px)`; s.top = `calc(${n.pos[2] * 100}% + ${n.pos[3]}px)`; s.transform = `translate(${-n.ancla[0] * 100}%,${-n.ancla[1] * 100}%)`; }
        else { s.position = 'absolute'; s.inset = 0; }
        if (n.escala) { s.transform = `scale(${n.escala})`; s.transformOrigin = '0 0'; }
        if (n.fondo) s.background = n.degradado ? `linear-gradient(${rgba(n.degradado[0])},${rgba(n.degradado[1])})` : rgba(n.fondo, n.alfa);
        if (n.radio) s.borderRadius = n.radio + 'px';
        if (n.trazo && n.trazo.borde) s.boxShadow = `0 0 0 ${n.trazo.g}px ${rgba(n.trazo.color)}`;
        if (n.margen) s.padding = `${n.margen[1]}px ${n.margen[0]}px`;
        if (n.lista) { s.display = 'flex'; s.flexDirection = n.lista.horizontal ? 'row' : 'column'; s.gap = n.lista.separa + 'px'; s.alignItems = 'center'; }
        if (n.rejilla) { s.display = 'grid'; s.gridTemplateColumns = `repeat(auto-fill,${n.rejilla[0][1]}px)`; s.gridAutoRows = n.rejilla[0][3] + 'px'; s.gap = n.rejilla[1][1] + 'px'; }
        padre.append(o);
        if (n.texto) {
          const t = n.texto, e = document.createElement('div');
          s.display = 'flex'; s.alignItems = { Top: 'flex-start', Center: 'center', Bottom: 'flex-end' }[t.y]; s.justifyContent = { Left: 'flex-start', Center: 'center', Right: 'flex-end' }[t.x];
          e.style.cssText = `font:${/Bold|One/.test(t.fuente) ? 700 : 500} ${t.tam * .92}px ${/One/.test(t.fuente) ? '"Fredoka One","Baloo 2",' : ''}Montserrat,"DejaVu Sans",sans-serif;line-height:1.15;color:${rgba(t.color, t.alfa)};text-align:${t.x.toLowerCase()};white-space:${t.parte ? 'pre-wrap' : 'pre'}`;
          if (n.trazo && !n.trazo.borde) e.style.webkitTextStroke = `${n.trazo.g}px ${rgba(n.trazo.color)}`, e.style.paintOrder = 'stroke';
          if (t.trazo > 0) e.style.textShadow = '1px 1px 0 #2a1d16,-1px 1px 0 #2a1d16,1px -1px 0 #2a1d16,-1px -1px 0 #2a1d16';
          if (t.rico) e.innerHTML = t.t.replace(/<font([^>]*)>/g, (_, a) => `<font style="${(a.match(/color="([^"]+)"/) || [, ''])[1] && 'color:' + a.match(/color="([^"]+)"/)[1]};${(a.match(/size="(\d+)"/) || [])[1] ? 'font-size:' + a.match(/size="(\d+)"/)[1] + 'px' : ''}">`); else e.textContent = t.t;
          o.append(e);
        }
        if (n.piezas) vistas.push([n, o]);
        for (const h of Object.values(n.hijos).filter(Boolean)) crear(h, o, n.lista ? "lista" : n.rejilla ? 'rejilla' : null);
        return o;
      };
      let cam;
      if (d.escena) { const [i, c] = dibujar(d.escena, d.camara, d.w, d.h, true); cam = c; i.style.position = 'fixed'; document.body.append(i); }
      const capa = document.createElement('div'); capa.style.cssText = 'position:fixed;inset:0'; document.body.append(capa);
      for (const b of Object.values(d.carteles)) {
        const p = new T.Vector3(...b.en).project(cam); b.pos = [0, (p.x + 1) / 2 * d.w, 0, (1 - p.y) / 2 * d.h]; b.ancla = [.5, .5];
        crear(b, capa);
      }
      crear(d.gui, capa);
      for (const [n, o] of vistas) { const w = o.offsetWidth, h = o.offsetHeight; const [i] = dibujar(n.piezas, n.camara, w, h, false); i.style.opacity = n.alfaImagen; o.prepend(i); }
      await new Promise(r => setTimeout(r, 300));
    }, d);
    await pag.screenshot({ path: path.join(carpeta, f.replace('.json', '.png')) });
    await pag.close(); console.log(f);
  }
  await nav.close();
})();
