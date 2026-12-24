// Bakes, for every weapon a hero can swap to, his combat animations in that weapon's own style (anim/playerClips.js)
// with that weapon's grip, plus the clips of the tools that are drawn in the hand. Animation-only glTF in
// assets/styles, numbers in assets/data/styles.json.  Usage: node tools/styles.mjs <path to vatBattles>
// The reader and the baker are the same as tools/convert.mjs.
import { NodeIO, Document } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { MeshoptDecoder } from 'meshoptimizer';
import { writeFileSync, readFileSync, mkdirSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const WEB = resolve(process.argv[2] || '../vatBattles'), OUT = resolve(import.meta.dirname, '../assets');
globalThis.localStorage = { getItem: () => null, setItem() {} };
const { createServer } = await import(pathToFileURL(`${WEB}/node_modules/vite/dist/node/index.js`).href);
const vite = await createServer({ root: WEB, logLevel: 'error', appType: 'custom', server: { middlewareMode: true, hmr: false, watch: null }, optimizeDeps: { noDiscovery: true } });
const web = p => vite.ssrLoadModule('/' + p);
const THREE = await vite.ssrLoadModule('three');
const { Rig, BONES, PARENT } = await web('src/characters/rig.js');
const { measure } = await web('src/characters/body.js');
const { Animator } = await web('src/anim/pose.js');
const { playerClips, STANCES, STYLE } = await web('src/anim/playerClips.js');
const { HEROES } = await web('src/combat/tuning.js');
const { fightingAs, equip, choices, ITEMS, BOON } = await web('src/combat/gear.js');
const { prop } = await web('src/characters/props.js');
await MeshoptDecoder.ready;
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({ 'meshopt.decoder': MeshoptDecoder });
const FPS = 30, V = () => new THREE.Vector3();

/** reads a fighter: joints in rest space and every primitive flattened into plain arrays */
async function read(id) {
  const doc = await io.read(`${WEB}/fighters/${id}/model.glb`), root = doc.getRoot();
  const world = n => new THREE.Matrix4().fromArray(n.getWorldMatrix());
  const J = {}; for (const n of root.listNodes()) if (BONES.includes(n.getName())) J[n.getName()] = V().setFromMatrixPosition(world(n));
  const meshes = [];
  for (const node of root.listNodes()) {
    const mesh = node.getMesh(); if (!mesh) continue;
    const skin = node.getSkin(); let m = world(node), names = null;
    if (skin) { const j = skin.listJoints(); names = j.map(x => x.getName()); m = world(j[0]).multiply(new THREE.Matrix4().fromArray(skin.getInverseBindMatrices().getElement(0, []))); }
    const nm = new THREE.Matrix3().getNormalMatrix(m);
    for (const prim of mesh.listPrimitives()) {
      const get = (s, size) => { const a = prim.getAttribute(s); if (!a) return null; const out = new Float32Array(a.getCount() * size), e = []; for (let i = 0; i < a.getCount(); i++) { a.getElement(i, e); for (let k = 0; k < size; k++) out[i * size + k] = e[k]; } return out; };
      const P = get('POSITION', 3), v = V(), N = get('NORMAL', 3) || flatNormals(P, prim.getIndices()?.getArray()), H = get('_HULL', 3) || N.slice();
      for (let i = 0; i < P.length; i += 3) { v.fromArray(P, i).applyMatrix4(m).toArray(P, i); for (const a of [N, H]) v.fromArray(a, i).applyMatrix3(nm).normalize().toArray(a, i); }
      const colA = prim.getAttribute('COLOR_0'), C = colA ? get('COLOR_0', 3) : null;
      let JI = null, W = null;
      if (skin && prim.getAttribute('JOINTS_0')) { JI = get('JOINTS_0', 4); W = get('WEIGHTS_0', 4); for (let i = 0; i < JI.length; i++) JI[i] = Math.max(0, BONES.indexOf(names[JI[i]])); }
      const cx = mesh.getExtras(), cloth = cx?.colorOut; // cloth panels carry one colour instead of vertex colours
      const tex = prim.getMaterial()?.getBaseColorTexture();
      meshes.push({ name: node.getName() || mesh.getName(), P, N, H, C: C || (cloth && Float32Array.from({ length: P.length }, (_, i) => cloth[i % 3])), mat: get('_MAT', 1) || (cloth && new Float32Array(P.length / 3).fill(cx.mat || 10)), uv: get('TEXCOORD_0', 2), JI, W, idx: prim.getIndices() ? Uint32Array.from(prim.getIndices().getArray()) : null, image: tex ? { data: tex.getImage(), mime: tex.getMimeType() } : null });
    }
  }
  const x = root.listScenes()[0].getExtras(); const extras = Object.keys(x).length ? x : root.listNodes().map(n => n.getExtras()).find(e => e && 'scale' in e) || {};
  return { id, J, meshes, x: extras };
}

function flatNormals(P, idx) {
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(P.slice(), 3)); if (idx) g.setIndex(new THREE.BufferAttribute(Uint32Array.from(idx), 1)); g.computeVertexNormals(); return Float32Array.from(g.attributes.normal.array);
}

function solid(D) {
  const g = D.meshes.find(m => m.name === 'body'), w = D.meshes.find(m => m.name === 'weapon');
  return measure(D.J, g.P, i => { let m = 0; for (let q = 1; q < 4; q++) if (g.W[i * 4 + q] > g.W[i * 4 + m]) m = q; return BONES[g.JI[i * 4 + m]]; }, w?.P);
}

/** plays one animation on the game's own animator and solver and records every bone */
function bake(D, body, stance, style, spec, weapon) {
  const rig = new Rig(D.J, D.x.scale || 1, D.x.lift || 0, weapon ? { ...body, weapon } : body, D.x.sheath);
  const an = new Animator(stance, style); an.weight = true; an.breath = 0;
  const frames = [], dt = 1 / FPS;
  for (let i = 0; i < 15; i++) rig.solve(an.update(dt)) ; // settle in the stance
  if (spec.clip) an.play(spec.clip, { hits: spec.hits || null, blend: spec.clip.blend });
  if (spec.move) for (let i = 0; i < 45; i++) rig.solve(an.update(dt, ...spec.move));
  const n = Math.max(2, Math.round(spec.dur * FPS) + 1);
  rig.dt = dt;
  for (let f = 0; f < n; f++) {
    rig.dt = dt; const P = f || !spec.clip ? an.update(dt, ...(spec.move || [])) : an.update(0); rig.solve(P);
    const bones = BONES.map((name, i) => { const par = PARENT[name], pi = BONES.indexOf(par); const q = rig.q[i].clone(), t = rig.p[i].clone(); if (par) { const inv = rig.q[pi].clone().invert(); t.sub(rig.p[pi]).applyQuaternion(inv); q.premultiply(inv); } return [t, q]; });
    const trs = m => { const t = V(), q = new THREE.Quaternion(), s = V(); m.decompose(t, q, s); return [t, q]; };
    const wm = rig.weapon.m.clone().compose(rig.weapon.p, rig.weapon.q, new THREE.Vector3(1, 1, 1));
    frames.push({ bones, root: trs(rig.root), weapon: trs(wm), sheath: rig.sheath ? trs(rig.sheath.m) : null });
  }
  return frames;
}

/** the same node names as a fighter, a speck of skin so the importer makes a skeleton, and the tracks */
async function write(D, anims, out) {
  const doc = new Document(), buf = doc.createBuffer(), scene = doc.createScene(D.id);
  const acc = (arr, type) => doc.createAccessor().setArray(arr).setType(type).setBuffer(buf);
  const rootNode = doc.createNode('root'); scene.addChild(rootNode);
  doc.getRoot().setDefaultScene(scene);
  const joints = BONES.map(n => doc.createNode(n));
  BONES.forEach((n, i) => { const par = PARENT[n], j = D.J[n]; joints[i].setTranslation((par ? j.clone().sub(D.J[par]) : j).toArray()); (par ? joints[BONES.indexOf(par)] : rootNode).addChild(joints[i]); });
  const ibm = new Float32Array(BONES.length * 16); BONES.forEach((n, i) => new THREE.Matrix4().makeTranslation(-D.J[n].x, -D.J[n].y, -D.J[n].z).toArray(ibm, i * 16));
  const skin = doc.createSkin('skin').setInverseBindMatrices(acc(ibm, 'MAT4')).setSkeleton(joints[0]); joints.forEach(j => skin.addJoint(j));
  const weaponNode = doc.createNode('weapon_pivot'), sheathNode = doc.createNode('sheath_pivot'); scene.addChild(weaponNode).addChild(sheathNode);
  const speck = doc.createPrimitive().setAttribute('POSITION', acc(Float32Array.from([0, 0, 0, .001, 0, 0, 0, .001, 0]), 'VEC3')).setAttribute('JOINTS_0', acc(new Uint8Array(12), 'VEC4')).setAttribute('WEIGHTS_0', acc(Float32Array.from([1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0]), 'VEC4'));
  rootNode.addChild(doc.createNode('body').setMesh(doc.createMesh('body').addPrimitive(speck)).setSkin(skin));
  const all = Object.values(anims).flat();
  const still = BONES.map((b, i) => { const par = PARENT[b], r = par ? D.J[b].clone().sub(D.J[par]) : D.J[b]; return all.every(f => f.bones[i][0].distanceTo(r) < 1e-4); });
  const times = {};
  for (const [name, frames] of Object.entries(anims)) {
    const a = doc.createAnimation(name), time = times[frames.length] ||= acc(Float32Array.from(frames, (_, i) => i / FPS), 'SCALAR');
    const track = (node, path, get) => {
      let o;
      if (path === 'rotation') { const q = new Int16Array(frames.length * 4); frames.forEach((f, i) => get(f).toArray().forEach((v, k) => q[i * 4 + k] = Math.round(v * 32767))); o = acc(q, 'VEC4').setNormalized(true); }
      else { const p = new Float32Array(frames.length * 3); frames.forEach((f, i) => get(f).toArray(p, i * 3)); o = acc(p, 'VEC3'); }
      const s = doc.createAnimationSampler().setInput(time).setOutput(o).setInterpolation('LINEAR'); a.addSampler(s).addChannel(doc.createAnimationChannel().setTargetNode(node).setTargetPath(path).setSampler(s));
    };
    BONES.forEach((b, i) => { track(joints[i], 'rotation', f => f.bones[i][1]); if (!still[i]) track(joints[i], 'translation', f => f.bones[i][0]); });
    for (const [node, key] of [[rootNode, 'root'], [weaponNode, 'weapon'], [sheathNode, 'sheath']]) if (frames[0][key]) { track(node, 'translation', f => f[key][0]); track(node, 'rotation', f => f[key][1]); }
  }
  { const s = D.x.scale || 1; rootNode.setScale([s, s, s]); }
  writeFileSync(`${OUT}/styles/${out}.glb`, await io.writeBinary(doc));
}

// the clips that change with what is in the hand; the specials keep the ones baked with the hero's own weapon
const COMBAT = ['idle', 'run', 'walk', 'l1', 'l2', 'l3', 'l4', 'heavy', 'riposte', 'exec', 'parry', 'parryHit', 'launch', 'sweep', 'brk', 'air1', 'air2', 'air3', 'air4', 'airSlam', 'dodgeF', 'dodgeB', 'dodgeL', 'dodgeR', 'hurt', 'die', 'plunge', 'chase'];
const TOOLS = { rifle: ['aim', 'gunshot'], picareta: ['aimThrow', 'toss1'] };
for (const id of ['shinkai', 'mikhail', 'thomas']) { const { palette, tune, ...o } = JSON.parse(readFileSync(`${WEB}/fighters/${id}/fighter.json`)); HEROES[id] = { ...o, tune: tune || {} }; }
mkdirSync(`${OUT}/styles`, { recursive: true });
BOON.has = () => true; // the forged and the found ones too
const data = {};
for (const id of ['shinkai', 'mikhail', 'thomas']) {
  const D = await read(id), body = solid(D), own = fightingAs(id).moves, start = fightingAs(id).trait;
  const run = async (key, mv, hold, H, names) => {
    const clips = playerClips(mv, id), S = STANCES[mv], style = { ...STYLE[mv], run: 1 }, anims = {}, info = {};
    for (const name of names) {
      let spec;
      if (name === 'idle') spec = { dur: 2.99 }; else if (name === 'run') spec = { dur: 1 / (style.freq * 1.25), move: [0, 6, 6] }; else if (name === 'walk') spec = { dur: 1 / (style.freq * .8), move: [0, 2, 6] };
      else { const c = clips[name]; if (!c?.K) continue; const h = H?.[name]; spec = { clip: c, dur: c.dur, hits: Array.isArray(h) && typeof h[1] === 'number' ? [h[1]] : null }; }
      anims[name] = bake(D, body, S, style, spec, hold); info[name] = +((anims[name].length - 1) / FPS).toFixed(3);
    }
    await write(D, anims, key);
    return info;
  };
  for (const k of choices(id, 'weapon')) {
    if (k === start) continue;
    equip(id, 'weapon', 0, k);
    const H = fightingAs(id), W = ITEMS[k], P = W.prop ? prop(W.prop) : null, hold = P ? P.hold : solid(D).weapon;
    const info = await run(`${id}_${k}`, H.moves, hold, H, COMBAT);
    data[`${id}_${k}`] = { clips: info, hits: H.hits, cancel: H.cancel, heavy: H.heavy };
    console.log(id, k, H.moves, Object.keys(info).length);
  }
  equip(id, 'weapon', 0, start);
  for (const [tool, names] of Object.entries(TOOLS)) {
    if (!choices(id, 'acc').includes(tool)) continue;
    data[`${id}_${tool}`] = { clips: await run(`${id}_${tool}`, own, prop(tool).hold, null, names) };
  }
}
writeFileSync(`${OUT}/data/styles.json`, JSON.stringify(data));
await vite.close();
