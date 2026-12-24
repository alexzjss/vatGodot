// Exports the weapons the web game builds in code (characters/props.js) as one glTF each, with the
// same vertex attributes as the fighters.  Usage: node tools/weapons.mjs <path to vatBattles>
import { NodeIO, Document } from '@gltf-transform/core';
import { writeFileSync, mkdirSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const WEB = resolve(process.argv[2] || '../vatBattles'), OUT = resolve(import.meta.dirname, '../assets/weapons');
globalThis.localStorage = { getItem: () => null, setItem() {} };
const { createServer } = await import(pathToFileURL(`${WEB}/node_modules/vite/dist/node/index.js`).href);
const vite = await createServer({ root: WEB, logLevel: 'error', appType: 'custom', server: { middlewareMode: true, hmr: false, watch: null }, optimizeDeps: { noDiscovery: true } });
const { prop } = await vite.ssrLoadModule('/src/characters/props.js');
mkdirSync(OUT, { recursive: true });
const THREE = await vite.ssrLoadModule('three');
/** the drill's turning part is a second geometry in the web game: here both are one mesh */
function merged(a, b) {
  const out = new THREE.BufferGeometry(), n = a.attributes.position.count;
  for (const k of Object.keys(a.attributes)) { if (!b.attributes[k]) continue; const x = a.attributes[k], y = b.attributes[k], v = new x.array.constructor(x.array.length + y.array.length); v.set(x.array); v.set(y.array, x.array.length); out.setAttribute(k, new THREE.BufferAttribute(v, x.itemSize)); }
  const idx = g => g.index ? Array.from(g.index.array) : Array.from({ length: g.attributes.position.count }, (_, i) => i);
  out.setIndex(new THREE.BufferAttribute(Uint32Array.from([...idx(a), ...idx(b).map(i => i + n)]), 1));
  return out;
}
// katana is the model of Shinkai's own blade: exported so the others never need it; the rest come from the web
for (const name of ['rubra', 'hatchet', 'drill', 'rapier', 'maul', 'cacadora', 'saqueadora', 'retalhadora', 'starcutter', 'osso', 'geada', 'chifre', 'noite', 'rifle', 'picareta', 'hook']) {
  const P0 = prop(name), g = P0.spin ? merged(P0.geo, P0.spin) : P0.geo, n = g.attributes.position.count, doc = new Document(), buf = doc.createBuffer();
  const acc = (a, type) => doc.createAccessor().setArray(a).setType(type).setBuffer(buf);
  const P = Float32Array.from(g.attributes.position.array), N = Float32Array.from(g.attributes.normal.array), H = (g.attributes.aSN || g.attributes.normal).array, C = g.attributes.aColor.array, M = g.attributes.aMat.array;
  const col = new Uint8Array(n * 4), uv = new Float32Array(n * 2), uv2 = new Float32Array(n * 2);
  for (let i = 0; i < n; i++) { for (let k = 0; k < 3; k++) col[i * 4 + k] = Math.round(Math.min(1, Math.max(0, C[i * 3 + k])) * 255); col[i * 4 + 3] = 255; uv.set([H[i * 3], H[i * 3 + 1]], i * 2); uv2.set([H[i * 3 + 2], M[i]], i * 2); }
  const prim = doc.createPrimitive().setMaterial(doc.createMaterial(name).setMetallicFactor(0).setRoughnessFactor(1))
    .setAttribute('POSITION', acc(P, 'VEC3')).setAttribute('NORMAL', acc(N, 'VEC3')).setAttribute('COLOR_0', acc(col, 'VEC4').setNormalized(true)).setAttribute('TEXCOORD_0', acc(uv, 'VEC2')).setAttribute('TEXCOORD_1', acc(uv2, 'VEC2'));
  if (g.index) prim.setIndices(acc(Uint32Array.from(g.index.array), 'SCALAR'));
  const scene = doc.createScene(name).addChild(doc.createNode('weapon').setMesh(doc.createMesh('weapon').addPrimitive(prim)));
  doc.getRoot().setDefaultScene(scene);
  writeFileSync(`${OUT}/${name}.glb`, await new NodeIO().writeBinary(doc));
}
console.log('ok');
await vite.close();
