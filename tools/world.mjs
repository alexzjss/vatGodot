// Builds the open world of the web game once and saves what Godot needs to walk it: the ground, what stands on it,
// the things that are repeated (trees, rocks, graves), every solid that stops a walker, and where things are.
// Usage: node tools/world.mjs <path to vatBattles>
import { NodeIO, Document } from '@gltf-transform/core';
import { weld } from '@gltf-transform/functions';
import { writeFileSync, mkdirSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const WEB = resolve(process.argv[2] || '../vatBattles'), OUT = resolve(import.meta.dirname, '../assets/world');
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
const web = p => vite.ssrLoadModule('/src/' + p);
const { Wild } = await web('world/wild/wild.js');
const L = await web('world/wild/land.js');
const D = await web('combat/wild/data.js');
const { SPOTS } = await web('world/wild/regions.js');
console.warn = () => {};

const scene = new THREE.Group(), A = new Wild(scene);
if (!A.ground_) A.build(scene);
// the web game slides the land under the player (a floating origin): everything here is saved in true world coordinates
const shifted = [scene, A.landG].filter(g => g.position.lengthSq() > 0);
for (const g of shifted) { console.log('undoing offset', g.position.toArray().join()); g.position.set(0, 0, 0); }
scene.updateMatrixWorld(true);
mkdirSync(OUT, { recursive: true });
const io = new NodeIO();
const terrain = new Set(A.ground_.list);
const CHUNK = 160;

/** triangles of one mesh, in the space given by m */
function tris(o, m, put) {
  const g = o.geometry, mat = Array.isArray(o.material) ? o.material[0] : o.material, pos = g.attributes.position;
  const col = g.attributes.aColor || g.attributes.color, kind = g.attributes.aMat, lay = g.attributes.aLay, nor = g.attributes.normal, idx = g.index;
  if (!col && !mat.color) return;
  const flat = col ? null : mat.color, total = idx ? idx.count : pos.count, nm = new THREE.Matrix3().getNormalMatrix(m);
  const v = new THREE.Vector3(), n = new THREE.Vector3();
  for (let t = 0; t + 2 < total; t += 3) {
    const corners = [];
    for (let c = 0; c < 3; c++) {
      const i = idx ? idx.getX(t + c) : t + c;
      v.fromBufferAttribute(pos, i).applyMatrix4(m);
      if (nor) n.fromBufferAttribute(nor, i).applyMatrix3(nm).normalize(); else n.set(0, 1, 0);
      corners.push({ p: [v.x, v.y, v.z], n: [n.x, n.y, n.z], c: flat ? [flat.r, flat.g, flat.b] : [col.getX(i), col.getY(i), col.getZ(i)], uv: lay ? [lay.getX(i), lay.getY(i)] : [flat ? 7 : kind ? kind.getX(i) : 0, 0], uv2: lay ? [lay.getZ(i), lay.getW(i)] : [0, 0] });
    }
    put(corners);
  }
}
const bin = () => ({ P: [], N: [], C: [], U: [], W: [] });
const push = (b, cs) => { for (const c of cs) { b.P.push(...c.p); b.N.push(...c.n); for (const x of c.c) b.C.push(Math.round(255 * Math.min(1, Math.max(0, x)))); b.C.push(255); b.U.push(...c.uv); b.W.push(...c.uv2); } };

async function write(file, nodes) {
  const doc = new Document(), buf = doc.createBuffer(), acc = (a, t) => doc.createAccessor().setArray(a).setType(t).setBuffer(buf), sc = doc.createScene('s'), mat = doc.createMaterial('m');
  let total = 0;
  for (const [name, b] of nodes) {
    if (!b.P.length) continue;
    total += b.P.length / 9;
    const prim = doc.createPrimitive().setMaterial(mat).setAttribute('POSITION', acc(Float32Array.from(b.P), 'VEC3')).setAttribute('NORMAL', acc(Float32Array.from(b.N), 'VEC3'))
      .setAttribute('COLOR_0', acc(Uint8Array.from(b.C), 'VEC4').setNormalized(true)).setAttribute('TEXCOORD_0', acc(Float32Array.from(b.U), 'VEC2')).setAttribute('TEXCOORD_1', acc(Float32Array.from(b.W), 'VEC2'));
    sc.addChild(doc.createNode(name).setMesh(doc.createMesh(name).addPrimitive(prim)));
  }
  await doc.transform(weld());
  writeFileSync(`${OUT}/${file}`, await io.writeBinary(doc));
  console.log(file, total | 0, 'tris');
}

// ---- the ground ----
await write('terrain.glb', A.ground_.list.map((m, i) => { const b = bin(); tris(m, m.matrixWorld, cs => push(b, cs)); return [`ground_${i}`, b]; }));

// ---- what stands on it, in squares so that only the near ones are drawn with shadows ----
const chunks = new Map();
const visible = o => { for (let x = o; x; x = x.parent) if (!x.visible) return false; return true; };
const landRoot = A.landG;
landRoot.traverse(o => {
  if (!o.isMesh || o.isInstancedMesh || terrain.has(o) || !visible(o)) return;
  const g = o.geometry, mat = Array.isArray(o.material) ? o.material[0] : o.material;
  if (!g?.attributes.position || !mat || g.isInstancedBufferGeometry) return;
  if (mat.transparent || mat.blending === THREE.AdditiveBlending || mat.side === THREE.BackSide) return;
  tris(o, o.matrixWorld, cs => {
    const x = (cs[0].p[0] + cs[1].p[0] + cs[2].p[0]) / 3, z = (cs[0].p[2] + cs[1].p[2] + cs[2].p[2]) / 3;
    const k = `c_${Math.floor(x / CHUNK)}_${Math.floor(z / CHUNK)}`;
    if (!chunks.has(k)) chunks.set(k, bin());
    push(chunks.get(k), cs);
  });
});
await write('scenery.glb', [...chunks]);

// ---- the repeated things: one mesh each, and where the copies stand ----
const protos = [], copies = {}, I = new THREE.Matrix4();
const proto = (name, mesh, list) => {
  const b = bin(); tris(mesh, I, cs => push(b, cs)); protos.push([name, b]);
  copies[name] = list.map(m => m.elements).map(e => [e[0], e[1], e[2], e[4], e[5], e[6], e[8], e[9], e[10], e[12], e[13], e[14]].map(v => +v.toFixed(3)));
};
A.woods.sets.forEach((S, k) => [0, 1].forEach(v => {
  const list = S.all.filter(t => t.v === v).map(t => new THREE.Matrix4().compose(new THREE.Vector3(t.x, t.h - .15, t.z), new THREE.Quaternion().setFromEuler(new THREE.Euler(0, t.r, 0)), new THREE.Vector3(t.s, t.s * (.9 + t.r * .05), t.s)));
  proto(`tree${k}_${v}`, S.near[v], list);
  proto(`treefar${k}_${v}`, S.far[v], []);
}));
A.scatter.forEach((s, i) => proto(`thing${i}`, s.m, s.list.map(t => t.o)));
await write('protos.glb', protos);

// ---- heights, solids and places ----
writeFileSync(`${OUT}/heights.bin`, Buffer.from(Float32Array.from(L.heights()).buffer));
const seen = new Set(), solids = [];
for (const list of A.tr.hash.land?.values?.() || []) for (const o of list) {
  if (seen.has(o) || o === A.gateBar || o === A.barnBar) continue; seen.add(o);
  solids.push(o.r !== undefined ? [0, o.x, o.z, o.r, o.top] : [1, o.x, o.z, o.hw, o.hd, o.c, o.s, o.top]);
}
const xz = v => [+v.x.toFixed(2), +v.z.toFixed(2)];
const groups = D.GROUPS.filter(g => g.zone === 'land').map(g => ({ id: g.id, at: xz(g.at), kinds: g.kinds, mul: g.mul || 1, once: !!g.once, great: !!g.great, night: !!g.night, locked: /open/.test(g.when?.toString() || ''), give: g.give || null }));
const loot = D.LOOT.filter(l => l[1] === 'land').map(([id, , at, give]) => ({ id, at: xz(at), give }));
const camps = Object.fromEntries(Object.entries(SPOTS.camps).map(([k, c]) => [k, { at: xz(c.at), yaw: c.yaw }]));
const places = Object.fromEntries(Object.entries(L.PLACE).map(([k, p]) => [k, { x: p.x, z: p.z, r: p.r, h: p.h }]));
const spots = {};
for (const k of ['forge', 'lookout', 'fire', 'barn', 'hatch', 'gate', 'plaza', 'stone', 'lift']) if (SPOTS[k]?.isVector3) spots[k] = xz(SPOTS[k]);
const roads = L.ROADS.map(r => ({ w: r.w, p: r.p.map(p => [p[0], p[1]]) }));
writeFileSync(`${OUT}/world.json`, JSON.stringify({ n: L.N, nz: L.NZ, step: L.STEP, water: L.WATER, lakes: L.LAKES, river: L.RIVER, barrier: L.BARRIER, pass: L.PASS, floor: L.FLOOR, roads, places, camps, spots, groups, loot, solids, copies }));
console.log('solids', solids.length, 'groups', groups.length, 'loot', loot.length, 'spots', Object.keys(spots).join(' '));
await vite.close();
process.exit(0);
