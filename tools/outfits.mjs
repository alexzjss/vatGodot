// The other clothes of the three (vatBattles fighters/<id>/gear, worn as characters/outfit.js does): the body
// from the gear file plus the hero's own hair, on the same joints as the fighter.
// Usage: node tools/outfits.mjs <path to vatBattles>
import { NodeIO, Document } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { weld } from '@gltf-transform/functions';
import { MeshoptDecoder } from 'meshoptimizer';
import { writeFileSync, mkdirSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const WEB = resolve(process.argv[2] || '../vatBattles'), OUT = resolve(import.meta.dirname, '../assets/outfits');
globalThis.localStorage = { getItem: () => null, setItem() {} };
const { createServer } = await import(pathToFileURL(`${WEB}/node_modules/vite/dist/node/index.js`).href);
const vite = await createServer({ root: WEB, logLevel: 'error', appType: 'custom', server: { middlewareMode: true, hmr: false, watch: null }, optimizeDeps: { noDiscovery: true } });
const THREE = await vite.ssrLoadModule('three');
const { BONES, PARENT } = await vite.ssrLoadModule('/src/characters/rig.js');
await MeshoptDecoder.ready;
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({ 'meshopt.decoder': MeshoptDecoder });
const V = () => new THREE.Vector3();

/** joints in rest space and every skinned primitive flattened, its joints renumbered to BONES */
async function read(path) {
  const doc = await io.read(path), root = doc.getRoot(), world = n => new THREE.Matrix4().fromArray(n.getWorldMatrix());
  const J = {}; for (const n of root.listNodes()) if (BONES.includes(n.getName())) J[n.getName()] = V().setFromMatrixPosition(world(n));
  const meshes = [];
  for (const node of root.listNodes()) {
    const mesh = node.getMesh(), skin = node.getSkin(); if (!mesh || !skin) continue;
    const joints = skin.listJoints(), names = joints.map(x => x.getName()), m = world(joints[0]).multiply(new THREE.Matrix4().fromArray(skin.getInverseBindMatrices().getElement(0, []))), nm = new THREE.Matrix3().getNormalMatrix(m);
    for (const prim of mesh.listPrimitives()) {
      if (!prim.getAttribute('JOINTS_0')) continue;
      const get = (s, size) => { const a = prim.getAttribute(s); if (!a) return null; const out = new Float32Array(a.getCount() * size), e = []; for (let i = 0; i < a.getCount(); i++) { a.getElement(i, e); for (let k = 0; k < size; k++) out[i * size + k] = e[k]; } return out; };
      const P = get('POSITION', 3), N = get('NORMAL', 3), H = get('_HULL', 3) || N.slice(), v = V();
      for (let i = 0; i < P.length; i += 3) { v.fromArray(P, i).applyMatrix4(m).toArray(P, i); for (const a of [N, H]) v.fromArray(a, i).applyMatrix3(nm).normalize().toArray(a, i); }
      const JI = get('JOINTS_0', 4); for (let i = 0; i < JI.length; i++) JI[i] = Math.max(0, BONES.indexOf(names[JI[i]]));
      const idx = prim.getIndices() ? Uint32Array.from(prim.getIndices().getArray()) : Uint32Array.from({ length: P.length / 3 }, (_, i) => i);
      meshes.push({ name: node.getName() || mesh.getName(), P, N, H, C: get('COLOR_0', 3), mat: get('_MAT', 1), JI, W: get('WEIGHTS_0', 4), idx });
    }
  }
  const x = root.listScenes()[0].getExtras(); const extras = Object.keys(x).length ? x : root.listNodes().map(n => n.getExtras()).find(e => e && ('scale' in e || 'hat' in e)) || {};
  return { J, meshes, x: extras };
}

/** one mesh out of several, or out of the triangles of one that pass keep(mesh, vertex) */
function join(list) {
  const parts = list.map(({ m, keep }) => { const re = new Int32Array(m.P.length / 3).fill(-1), src = [], idx = []; for (let t = 0; t < m.idx.length; t += 3) { const tri = [m.idx[t], m.idx[t + 1], m.idx[t + 2]]; if (keep && !tri.every(i => keep(m, i))) continue; for (const i of tri) { if (re[i] < 0) { re[i] = src.length; src.push(i); } idx.push(re[i]); } } return { m, src, idx }; });
  const gather = (key, size, fill) => { const out = []; for (const p of parts) for (const i of p.src) for (let k = 0; k < size; k++) out.push(p.m[key] ? p.m[key][i * size + k] : fill); return Float32Array.from(out); };
  const idx = []; let base = 0; for (const p of parts) { for (const i of p.idx) idx.push(i + base); base += p.src.length; }
  return { P: gather('P', 3, 0), N: gather('N', 3, 0), H: gather('H', 3, 0), C: gather('C', 3, 1), mat: gather('mat', 1, 0), JI: gather('JI', 4, 0), W: gather('W', 4, 0), idx: Uint32Array.from(idx) };
}

async function write(D, m, x, out) {
  const doc = new Document(), buf = doc.createBuffer(), scene = doc.createScene('outfit');
  doc.getRoot().setDefaultScene(scene);
  const acc = (arr, type) => doc.createAccessor().setArray(arr).setType(type).setBuffer(buf);
  const rootNode = doc.createNode('root'); scene.addChild(rootNode);
  const joints = BONES.map(n => doc.createNode(n));
  BONES.forEach((n, i) => { const par = PARENT[n], j = D.J[n]; joints[i].setTranslation((par ? j.clone().sub(D.J[par]) : j).toArray()); (par ? joints[BONES.indexOf(par)] : rootNode).addChild(joints[i]); });
  const ibm = new Float32Array(BONES.length * 16); BONES.forEach((n, i) => new THREE.Matrix4().makeTranslation(-D.J[n].x, -D.J[n].y, -D.J[n].z).toArray(ibm, i * 16));
  const skin = doc.createSkin('skin').setInverseBindMatrices(acc(ibm, 'MAT4')).setSkeleton(joints[0]); joints.forEach(j => skin.addJoint(j));
  const n = m.P.length / 3, col = new Uint8Array(n * 4), uv = new Float32Array(n * 2), uv2 = new Float32Array(n * 2);
  for (let i = 0; i < n; i++) { for (let k = 0; k < 3; k++) col[i * 4 + k] = Math.round(Math.min(1, Math.max(0, m.C[i * 3 + k])) * 255); col[i * 4 + 3] = 255; uv.set([m.H[i * 3], m.H[i * 3 + 1]], i * 2); uv2.set([m.H[i * 3 + 2], m.mat[i]], i * 2); }
  const prim = doc.createPrimitive().setMaterial(doc.createMaterial('outfit').setMetallicFactor(0).setRoughnessFactor(1))
    .setAttribute('POSITION', acc(m.P, 'VEC3')).setAttribute('NORMAL', acc(m.N, 'VEC3')).setAttribute('COLOR_0', acc(col, 'VEC4').setNormalized(true)).setAttribute('TEXCOORD_0', acc(uv, 'VEC2')).setAttribute('TEXCOORD_1', acc(uv2, 'VEC2'))
    .setAttribute('JOINTS_0', acc(Uint8Array.from(m.JI), 'VEC4')).setAttribute('WEIGHTS_0', acc(Float32Array.from(m.W), 'VEC4')).setIndices(acc(m.idx, 'SCALAR'));
  rootNode.addChild(doc.createNode('body').setMesh(doc.createMesh('body').addPrimitive(prim)).setSkin(skin));
  const s = x.scale || 1; rootNode.setScale([s, s, s]);
  await doc.transform(weld());
  writeFileSync(out, await io.writeBinary(doc));
}

mkdirSync(OUT, { recursive: true });
for (const id of ['shinkai', 'mikhail', 'thomas']) {
  const D = await read(`${WEB}/fighters/${id}/model.glb`), body = D.meshes.find(m => m.name === 'body');
  const hair = (m, i) => Math.abs(m.mat[i] - 3) < .5;
  for (const name of ['base', 'hunter', 'plate', 'xmas']) {
    const G = await read(`${WEB}/fighters/${id}/gear/${name}.glb`), hat = G.x.hat;
    // under a hat the hair above its brim is left out
    const keep = hat ? (m, i) => hair(m, i) && m.P[i * 3 + 1] <= hat[0] + hat[1] * m.P[i * 3 + 2] + .006 : hair;
    await write(D, join([{ m: body, keep }, ...G.meshes.map(m => ({ m }))]), D.x, `${OUT}/${id}_${name}.glb`);
    console.log(id, name, G.meshes.map(m => m.name).join(','));
  }
}
await vite.close();
