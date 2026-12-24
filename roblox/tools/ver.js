// Dibuja con three.js el volcado de piezas de pruebas/ver_modelos.luau (vista aproximada, no es Roblox).
//   node tools/ver.js piezas.json salida.png [fila|escena.json]
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const [, , entrada, salida, camara] = process.argv;
const three = process.env.THREE; // ruta a three.module.min.js
if (!three) throw new Error('Falta la variable THREE con la ruta de three.module.min.js');
(async () => {
  const datos = JSON.parse(fs.readFileSync(entrada));
  const cam = camara ? JSON.parse(camara) : null;
  const nav = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  const pag = await nav.newPage({ viewport: { width: cam ? 1280 : 1500, height: cam ? 720 : 900 } });
  pag.on('console', m => console.log(m.text())); pag.on('pageerror', e => console.log(String(e)));
  await pag.route('http://local/**', r => {
    const u = new URL(r.request().url()).pathname;
    if (u === '/three.js') return r.fulfill({ contentType: 'text/javascript', body: fs.readFileSync(three) });
    r.fulfill({ contentType: 'text/html', body: '<body style="margin:0"></body>' });
  });
  await pag.goto('http://local/');
  await pag.evaluate(async ({ datos, cam, cerca }) => {
    const T = await import('http://local/three.js');
    const W = innerWidth, H = innerHeight;
    const ren = new T.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
    ren.setSize(W, H); document.body.append(ren.domElement);
    ren.shadowMap.enabled = true; ren.shadowMap.type = T.PCFSoftShadowMap;
    const geo = { caja: new T.BoxGeometry(1, 1, 1), bola: new T.SphereGeometry(.5, 24, 16), cilindro: new T.CylinderGeometry(.5, .5, 1, 28).rotateZ(Math.PI / 2) };
    const col = k => new T.Color().setRGB(k[0], k[1], k[2], T.SRGBColorSpace);
    const mats = {};
    const poner = (esc, piezas) => { for (const p of piezas) {
      const cl = p.k + p.a + p.m;
      const m = mats[cl] ||= p.m === 'Neon' ? new T.MeshBasicMaterial({ color: col(p.k), transparent: p.a < 1, opacity: p.a })
        : new T.MeshStandardMaterial({ color: col(p.k), roughness: p.m === 'Metal' ? .45 : .75, metalness: p.m === 'Metal' ? .25 : 0, transparent: p.a < 1, opacity: p.a, depthWrite: p.a === 1 });
      const o = new T.Mesh(geo[p.f] || geo.caja, m); const c = p.c;
      o.matrix.set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1).scale(new T.Vector3(...p.t));
      o.matrixAutoUpdate = false; o.castShadow = p.s && p.a === 1; o.receiveShadow = true; esc.add(o);
    } };
    const luces = (esc, R, cx, cz) => { esc.add(new T.HemisphereLight(0xffffff, 0xb0a0a0, 1.7));
      const s = new T.DirectionalLight(0xfff0d8, 2.2); s.position.set(cx + 40, 70, cz - 30); s.target.position.set(cx, 0, cz); esc.add(s, s.target);
      s.castShadow = true; s.shadow.mapSize.set(4096, 4096); Object.assign(s.shadow.camera, { left: -R, right: R, top: R, bottom: -R, far: 220 }); s.shadow.normalBias = .05; };
    if (cam) {
      const e = new T.Scene(); e.background = new T.Color(0x9fd0f0); luces(e, 70, cam.a[0], cam.a[2]); poner(e, datos);
      const c = new T.PerspectiveCamera(cam.fov, W / H, 1, 2000); c.position.set(...cam.de); c.lookAt(...cam.a); ren.render(e, c); return;
    }
    ren.autoClear = false; ren.setClearColor(0x3a2b26); ren.clear();
    datos.forEach((d, i) => { const e = new T.Scene(); luces(e, 8, (i % 6) * 5, 0); poner(e, d.piezas);
      const c = new T.PerspectiveCamera(24, (W / 6) / (H / 2), .1, 100); const x = (i % 6) * 5; const g = (cerca.g) * Math.PI / 180;
      if (cerca.c) c.fov = 10, c.updateProjectionMatrix(); c.position.set(x + Math.sin(g) * -19, 5.2, -Math.cos(g) * 19); c.lookAt(x, cerca.c ? 4.7 : 3.7, 0);
      const X = (i % 6) * W / 6, Y = i < 6 ? H / 2 : 0; ren.setViewport(X, Y, W / 6, H / 2); ren.setScissor(X, Y, W / 6, H / 2); ren.setScissorTest(true); ren.render(e, c); });
  }, { datos, cam, cerca: { g: +(process.env.GIRO || 25), c: !!process.env.CERCA } });
  await pag.screenshot({ path: salida });
  await nav.close();
})();
