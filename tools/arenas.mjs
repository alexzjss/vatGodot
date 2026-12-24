// Runs every arena of the web game and saves its solid geometry (vertex colour + surface kind).
// Usage: node tools/arenas.mjs <path to vatBattles>
import { NodeIO, Document } from '@gltf-transform/core';
import { weld } from '@gltf-transform/functions';
import { writeFileSync, mkdirSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const WEB = resolve(process.argv[2] || '../vatBattles'), OUT = resolve(import.meta.dirname, '../assets');
// enough of a browser for code that paints small canvases while building a stage
const ctx = new Proxy({}, { get: (t, k) => k in t ? t[k] : k === 'getImageData' || k === 'createImageData' ? (a, b, w = 1, h = 1) => ({ data: new Uint8ClampedArray(w * h * 4) }) : k === 'measureText' ? () => ({ width: 1 }) : /^create/.test(k) ? () => ({ addColorStop() {} }) : () => {}, set: (t, k, v) => (t[k] = v, true) });
const canvas = () => ({ width: 1, height: 1, style: {}, getContext: () => ctx, addEventListener() {}, toDataURL: () => '' });
globalThis.document = { createElement: canvas, createElementNS: canvas, querySelector: () => null, addEventListener() {}, fonts: { ready: Promise.resolve() } };
globalThis.Path2D = class { moveTo() {} lineTo() {} closePath() {} arc() {} rect() {} quadraticCurveTo() {} bezierCurveTo() {} ellipse() {} addPath() {} };
globalThis.localStorage = { getItem: () => null, setItem() {} };
globalThis.window = globalThis; globalThis.addEventListener = () => {}; globalThis.Image = class { set src(v) {} addEventListener() {} };
const { createServer } = await import(pathToFileURL(`${WEB}/node_modules/vite/dist/node/index.js`).href);
const vite = await createServer({ root: WEB, logLevel: 'error', appType: 'custom', server: { middlewareMode: true, hmr: false, watch: null }, optimizeDeps: { noDiscovery: true } });
const THREE = await vite.ssrLoadModule('three');
const { ARENAS } = await vite.ssrLoadModule('/src/world/arenas.js');
console.warn = () => {};
const io = new NodeIO(), MAX = 600000; // triangles kept per stage

function collect(root) {
  const P = [], N = [], C = [], K = [];
  root.updateMatrixWorld(true);
  const visible = o => { for (let x = o; x; x = x.parent) if (!x.visible) return false; return true; };
  const v = new THREE.Vector3(), n = new THREE.Vector3(), m = new THREE.Matrix4(), im = new THREE.Matrix4(), nm = new THREE.Matrix3();
  root.traverse(o => {
    if (!o.isMesh || !visible(o)) return;
    const g = o.geometry, mat = Array.isArray(o.material) ? o.material[0] : o.material, pos = g?.attributes.position;
    if (!pos || !mat) return;
    const col = g.attributes.aColor || g.attributes.color, kind = g.attributes.aMat;
    // skies, smoke and light shafts are see-through or additive: the Godot side makes its own
    if (mat.transparent || mat.blending === THREE.AdditiveBlending || mat.side === THREE.BackSide) return;
    let flat = null;
    if (!col) { if (!mat.color) return; flat = mat.color; }
    const nor = g.attributes.normal, idx = g.index, total = idx ? idx.count : pos.count;
    const count = o.isInstancedMesh ? o.count : 1;
    for (let inst = 0; inst < count; inst++) {
      m.copy(o.matrixWorld); if (o.isInstancedMesh) { o.getMatrixAt(inst, im); m.multiply(im); }
      if (Math.abs(m.determinant()) < 1e-9) continue;
      nm.getNormalMatrix(m);
      for (let t = 0; t + 2 < total && K.length < MAX * 3; t += 3) {
        for (let c = 0; c < 3; c++) {
          const i = idx ? idx.getX(t + c) : t + c;
          v.fromBufferAttribute(pos, i).applyMatrix4(m); P.push(v.x, v.y, v.z);
          if (nor) n.fromBufferAttribute(nor, i).applyMatrix3(nm).normalize(); else n.set(0, 1, 0); N.push(n.x, n.y, n.z);
          if (flat) C.push(flat.r, flat.g, flat.b); else C.push(col.getX(i), col.getY(i), col.getZ(i));
          K.push(flat ? 7 : kind ? kind.getX(i) : 0);
        }
      }
    }
  });
  return { P, N, C, K };
}

mkdirSync(`${OUT}/arenas`, { recursive: true });
const index = {}, failed = [];
for (const [name, [Class, title]] of Object.entries(ARENAS)) {
  if (name === 'wild') continue;
  try {
    const group = new THREE.Group(), A = new Class(group);
    A.setPhase?.(0, true); A.update?.(1 / 60);
    const { P, N, C, K } = collect(group);
    if (!K.length) throw new Error('no solid geometry');
    const n = K.length, col = new Uint8Array(n * 4), uv2 = new Float32Array(n * 2), pos = Float32Array.from(P);
    for (let i = 0; i < n; i++) { for (let k = 0; k < 3; k++) col[i * 4 + k] = Math.round(255 * Math.min(1, Math.max(0, C[i * 3 + k]))); col[i * 4 + 3] = 255; uv2[i * 2] = K[i]; }
    const doc = new Document(), buf = doc.createBuffer(), acc = (a, t) => doc.createAccessor().setArray(a).setType(t).setBuffer(buf);
    const prim = doc.createPrimitive().setMaterial(doc.createMaterial('stage')).setAttribute('POSITION', acc(pos, 'VEC3')).setAttribute('NORMAL', acc(Float32Array.from(N), 'VEC3'))
      .setAttribute('COLOR_0', acc(col, 'VEC4').setNormalized(true)).setAttribute('TEXCOORD_0', acc(uv2, 'VEC2'));
    doc.createScene(name).addChild(doc.createNode(name).setMesh(doc.createMesh(name).addPrimitive(prim)));
    
    await doc.transform(weld());
    writeFileSync(`${OUT}/arenas/${name}.glb`, await io.writeBinary(doc));
    index[name] = { title, radius: A.R || 15 };
    console.log(name, (n / 3 | 0), 'tris');
  } catch (e) { failed.push([name, e.message.slice(0, 120)]); }
}
writeFileSync(`${OUT}/data/arenas.json`, JSON.stringify(index, null, 1));
console.log(Object.keys(index).length, 'arenas; failed:', failed);
await vite.close();
