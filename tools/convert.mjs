// Converts the fighters of the web game into glTF files Godot can read, with their code-driven
// animations baked into bone tracks.  Usage: node tools/convert.mjs <path to vatBattles>
import { weld } from '@gltf-transform/functions';
import { NodeIO, Document } from '@gltf-transform/core';
import { ALL_EXTENSIONS, EXTTextureWebP } from '@gltf-transform/extensions';
import { MeshoptDecoder } from 'meshoptimizer';
import { writeFileSync, readFileSync, existsSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const WEB = resolve(process.argv[2] || '../vatBattles'), OUT = resolve(import.meta.dirname, '../assets');
globalThis.localStorage = { getItem: () => null, setItem() {} };
// the web game is loaded through its own bundler, which understands import.meta.glob
const { createServer } = await import(pathToFileURL(`${WEB}/node_modules/vite/dist/node/index.js`).href);
const vite = await createServer({ root: WEB, logLevel: 'error', appType: 'custom', server: { middlewareMode: true, hmr: false, watch: null }, optimizeDeps: { noDiscovery: true } });
const web = p => vite.ssrLoadModule('/' + p);
const THREE = await vite.ssrLoadModule('three');
const { Rig, BONES, PARENT } = await web('src/characters/rig.js');
const { measure } = await web('src/characters/body.js');
const { Animator } = await web('src/anim/pose.js');
const { playerClips, STANCES, STYLE } = await web('src/anim/playerClips.js');
const { BOSSES } = await web('src/combat/bosses.js');
const { TUNE } = await web('src/combat/tuning.js');
const { CHAPTERS } = await web('src/campaign.js');
const { fightingAs, loadout, ITEMS } = await web('src/combat/gear.js');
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

async function write(D, anims, weaponGeo, out = D.id) {
  const doc = new Document(), buf = doc.createBuffer(), scene = doc.createScene(D.id);
  doc.createExtension(EXTTextureWebP);
  const acc = (arr, type) => doc.createAccessor().setArray(arr).setType(type).setBuffer(buf);
  const rootNode = doc.createNode('root'); scene.addChild(rootNode);
  const joints = BONES.map(n => doc.createNode(n));
  BONES.forEach((n, i) => { const par = PARENT[n], j = D.J[n]; const t = par ? j.clone().sub(D.J[par]) : j; joints[i].setTranslation(t.toArray()); (par ? joints[BONES.indexOf(par)] : rootNode).addChild(joints[i]); });
  const ibm = new Float32Array(BONES.length * 16); BONES.forEach((n, i) => new THREE.Matrix4().makeTranslation(-D.J[n].x, -D.J[n].y, -D.J[n].z).toArray(ibm, i * 16));
  const skin = doc.createSkin('skin').setInverseBindMatrices(acc(ibm, 'MAT4')).setSkeleton(joints[0]); joints.forEach(j => skin.addJoint(j));
  const weaponNode = doc.createNode('weapon_pivot'), sheathNode = doc.createNode('sheath_pivot'); scene.addChild(weaponNode).addChild(sheathNode);
  const addMesh = (m, name, parent, skinned) => {
    const n = m.P.length / 3, col = new Float32Array(n * 4), uv = new Float32Array(n * 2), uv2 = new Float32Array(n * 2), uvA = new Float32Array(n * 2);
    for (let i = 0; i < n; i++) { col.set(m.C ? m.C.subarray(i * 3, i * 3 + 3) : [1, 1, 1], i * 4); col[i * 4 + 3] = 1; uv.set([m.H[i * 3], m.H[i * 3 + 1]], i * 2); uv2.set([m.H[i * 3 + 2], m.mat ? m.mat[i] : 0], i * 2); }
    const mat = doc.createMaterial(name).setMetallicFactor(0).setRoughnessFactor(1);
    if (m.image) mat.setBaseColorTexture(doc.createTexture(name).setImage(m.image.data).setMimeType(m.image.mime));
    // the face keeps its real texture coordinates; everything else carries the smoothed outline normal there
    const prim = doc.createPrimitive().setMaterial(mat).setAttribute('POSITION', acc(m.P, 'VEC3')).setAttribute('NORMAL', acc(m.N, 'VEC3')).setAttribute('COLOR_0', acc(Uint8Array.from(col, v => Math.round(Math.min(1, Math.max(0, v)) * 255)), 'VEC4').setNormalized(true))
      .setAttribute('TEXCOORD_0', acc(m.image && m.uv ? m.uv : uv, 'VEC2')).setAttribute('TEXCOORD_1', acc(uv2, 'VEC2'));
    if (m.idx) prim.setIndices(acc(m.idx, 'SCALAR'));
    if (skinned) prim.setAttribute('JOINTS_0', acc(Uint8Array.from(m.JI), 'VEC4')).setAttribute('WEIGHTS_0', acc(Float32Array.from(m.W), 'VEC4'));
    const node = doc.createNode(name).setMesh(doc.createMesh(name).addPrimitive(prim)); if (skinned) node.setSkin(skin); parent.addChild(node);
  };
  for (const m of D.meshes) {
    if (m.name === 'weapon') { if (!weaponGeo) addMesh(m, 'weapon', weaponNode, false); continue; }
    if (m.name === 'sheath') { addMesh(m, 'sheath', sheathNode, false); continue; }
    if (!m.JI) { // cloth panels: hung from the hips, swayed by the shader
      const h = BONES.indexOf('hips'), n = m.P.length / 3; m.JI = new Float32Array(n * 4); m.W = new Float32Array(n * 4); for (let i = 0; i < n; i++) { m.JI[i * 4] = h; m.W[i * 4] = 1; }
    }
    addMesh(m, m.name, rootNode, true);
  }
  if (weaponGeo) addMesh(weaponGeo, 'weapon', weaponNode, false);
  const all = Object.values(anims).flat();
  // a bone whose offset never leaves its rest place needs no position track
  const still = BONES.map((b, i) => { const par = PARENT[b], r = par ? D.J[b].clone().sub(D.J[par]) : D.J[b]; return all.every(f => f.bones[i][0].distanceTo(r) < 1e-4); });
  const times = {};
  for (const [name, frames] of Object.entries(anims)) {
    const a = doc.createAnimation(name), time = times[frames.length] ||= acc(Float32Array.from(frames, (_, i) => i / FPS), 'SCALAR');
    const track = (node, path, get) => {
      let out, o;
      if (path === 'rotation') { out = new Int16Array(frames.length * 4); frames.forEach((f, i) => get(f).toArray().forEach((v, k) => out[i * 4 + k] = Math.round(v * 32767))); o = acc(out, 'VEC4').setNormalized(true); }
      else { out = new Float32Array(frames.length * 3); frames.forEach((f, i) => get(f).toArray(out, i * 3)); o = acc(out, 'VEC3'); }
      const s = doc.createAnimationSampler().setInput(time).setOutput(o).setInterpolation('LINEAR'); a.addSampler(s).addChannel(doc.createAnimationChannel().setTargetNode(node).setTargetPath(path).setSampler(s));
    };
    BONES.forEach((b, i) => { track(joints[i], 'rotation', f => f.bones[i][1]); if (!still[i]) track(joints[i], 'translation', f => f.bones[i][0]); });
    for (const [node, key] of [[rootNode, 'root'], [weaponNode, 'weapon'], [sheathNode, 'sheath']]) if (frames[0][key]) { track(node, 'translation', f => f[key][0]); track(node, 'rotation', f => f[key][1]); }
  }
  { const s = D.x.scale || 1; rootNode.setScale([s, s, s]); }
  await doc.transform(weld());
  writeFileSync(`${OUT}/fighters/${out}.glb`, await io.writeBinary(doc));
}

const geoOf = g => ({ P: Float32Array.from(g.attributes.position.array), N: Float32Array.from(g.attributes.normal.array), H: Float32Array.from((g.attributes.aSN || g.attributes.normal).array), C: g.attributes.aColor && Float32Array.from(g.attributes.aColor.array), mat: g.attributes.aMat && Float32Array.from(g.attributes.aMat.array), idx: g.index ? Uint32Array.from(g.index.array) : null });
const { HEROES } = await web('src/combat/tuning.js');
for (const id of ['shinkai', 'mikhail', 'thomas']) { const { palette, tune, ...o } = JSON.parse(readFileSync(`${WEB}/fighters/${id}/fighter.json`)); HEROES[id] = { ...o, tune: tune || {} }; }
const data = {};
const only = (o, keys) => Object.fromEntries(keys.filter(k => o[k] !== undefined).map(k => [k, o[k]]));

for (const id of ['shinkai', 'mikhail', 'thomas']) {
  const D = await read(id), body = solid(D), H = fightingAs(id), mv = H.moves, clips = playerClips(mv, id), L = loadout(id);
  const P = L && ITEMS[L.weapon].prop ? prop(ITEMS[L.weapon].prop) : null;
  const S = STANCES[mv], style = { ...STYLE[mv], run: 1 }, anims = {}, info = {};
  const spec = { idle: { dur: 2.99 }, run: { dur: 1 / (style.freq * 1.25), move: [0, 6, 6] }, walk: { dur: 1 / (style.freq * .8), move: [0, 2, 6] } };
  const hitsOf = k => { const h = H[k]; return Array.isArray(h) && typeof h[1] === 'number' ? [h[1]] : null; };
  for (const [name, c] of Object.entries(clips)) if (c?.K) spec[name] = { clip: c, dur: c.dur, hits: hitsOf(name) };
  for (const [name, s] of Object.entries(spec)) { anims[name] = bake(D, body, S, style, s, P?.hold); info[name] = +((anims[name].length - 1) / FPS).toFixed(3); }
  await write(D, anims, P ? geoOf(P.geo) : null);
  data[id] = { moves: mv, clips: info, stats: JSON.parse(JSON.stringify(H)) };
  console.log(id, Object.keys(anims).length, 'animations');
}
// every opponent of the web game that has a model of its own (the open world comes after, from wild.mjs)
const KEEP = ['idle', 'walk', 'intro', 'die', 'broken', 'recoil', 'phase', 'execHit', 'taunt', 'hurt'];
const bosses = {}, failed = [];
for (const [id, C] of Object.entries(BOSSES)) {
  if (C.arena === 'wild' || id === 'dummy') continue;
  const fig = C.fig || id;
  if (!existsSync(`${WEB}/fighters/${fig}/model.glb`) || id === 'beast') continue; // drawn by code: see below
  if (!Object.keys(C.attacks || {}).length || !C.clips || id === 'wyrm') continue; // handled below
  try {
    const D = await read(fig), body = solid(D), style = C.style || { freq: 1.3, stride: .38, lean: 10 }, anims = {}, info = {};
    const G = C.prop ? prop(C.prop) : null;
    const spec = { idle: { dur: 2.99 }, walk: { dur: 1 / style.freq, move: [0, 2.4, 4] } };
    for (const name of new Set([...Object.keys(C.attacks), ...KEEP])) { const c = C.clips[name]; if (c?.K) spec[name] = { clip: c, dur: Math.min(c.dur, 8), hits: C.attacks[name]?.hits?.map(h => h.t) || null }; }
    for (const [name, s] of Object.entries(spec)) { anims[name] = bake(D, body, C.stance, style, s, G?.hold); info[name] = +((anims[name].length - 1) / FPS).toFixed(3); }
    await write(D, anims, G ? geoOf(G.geo) : null, id);
    const mf = `${WEB}/fighters/${fig}/fighter.json`, meta = existsSync(mf) ? JSON.parse(readFileSync(mf)) : { name: id[0].toUpperCase() + id.slice(1) };
    bosses[id] = { name: C.name || meta.name, title: C.title || '', arena: C.arena, big: !!C.big, hp: C.tune?.hp || TUNE.boss?.hp || 6000, color: C.warm || meta.palette?.a || '#ff3866', phases: (C.phases || []).map(p => p[1] || p[0]), clips: info, attacks: C.attacks, then: C.then || [], tune: TUNE[id] || TUNE[fig] || {} };
    console.log(id, Object.keys(anims).length);
  } catch (e) { failed.push([id, e.message.slice(0, 160)]); }
}
// the three who come down sick: the hero's own body gone green, the hatchet and the way they use it
{
  const { TURNED_ATTACKS, turnedClips } = await web('src/combat/turned.js');
  const { HATCHET } = await web('src/anim/weaponClips.js');
  const G = prop('hatchet');
  for (const hero of ['thomas', 'shinkai', 'mikhail']) {
    const id = `sick_${hero}`, C = BOSSES[id], D = await read(hero), body = solid(D), anims = {}, info = {};
    // the face is painted by a picture and keeps it; everything else is drained towards green
    for (const m of D.meshes) if (m.C) for (let i = 0; i < m.C.length; i += 3) { const l = (m.C[i] + m.C[i + 1] + m.C[i + 2]) / 3; m.C[i] = m.C[i] * .55 + l * .2; m.C[i + 1] = m.C[i + 1] * .7 + l * .35 + .02; m.C[i + 2] = m.C[i + 2] * .45 + l * .15; }
    D.meshes = D.meshes.filter(m => m.name !== 'weapon' && m.name !== 'sheath');
    const style = { freq: 1.4, stride: .38, lean: 12 }, spec = { idle: { dur: 2.99 }, walk: { dur: 1 / style.freq, move: [0, 2.4, 4] } };
    for (const name of new Set([...Object.keys(TURNED_ATTACKS), ...KEEP])) { const c = turnedClips[name]; if (c?.K) spec[name] = { clip: c, dur: Math.min(c.dur, 8), hits: TURNED_ATTACKS[name]?.hits?.map(h => h.t) || null }; }
    for (const [name, s] of Object.entries(spec)) { anims[name] = bake(D, body, HATCHET, style, s, G?.hold); info[name] = +((anims[name].length - 1) / FPS).toFixed(3); }
    await write(D, anims, geoOf(G.geo), id);
    const attacks = { ...TURNED_ATTACKS };
    delete attacks.cough; // they stop to cough: a rest, not an attack
    bosses[id] = { name: C.name, title: C.title, arena: C.arena, big: false, hp: 3200, color: C.warm, phases: C.phases.map(p => p[1] || p[0]), clips: info, attacks, then: [], tune: {} };
    console.log(id, Object.keys(anims).length);
  }
}
// The walking parts of these chapters have nobody to fight: in the duel each one is the run of fights that follows it.
const run = (id, then, arena) => { const C = BOSSES[id]; bosses[id] = { name: C.name, title: C.title, arena, big: false, hp: 0, color: C.warm, phases: [], clips: {}, attacks: {}, then, tune: {}, gauntlet: true }; };
// (the models drawn by code: posed and written by creatures.mjs)
const { creatures } = await import('./creatures.mjs');
Object.assign(bosses, await creatures({ web, THREE, io, WEB, OUT }));
// the open world (wild.mjs)
const { wild } = await import('./wild.mjs');
Object.assign(bosses, await wild({ web, THREE, WEB, BONES, read, solid, bake, write, geoOf }));
run('kansas', ['reaper', 'shade'], 'woods');
run('prison', ['x09', 'depths'], 'prison');
run('hunts', ['wendigo', 'serpent', 'thunder', 'frogman', 'piasa', 'primordial', 'raven'], 'camp');
data.cronos = bosses.cronos;
writeFileSync(`${OUT}/data/fighters.json`, JSON.stringify(data, (k, v) => typeof v === 'function' ? undefined : v));
writeFileSync(`${OUT}/data/bosses.json`, JSON.stringify(bosses, (k, v) => typeof v === 'function' ? undefined : v));
const PT = {
  door: ['A Porta Aberta', 'Alguém deixou a porta do bunker aberta. Segure o bunker.'], ouroboros: ['Ritual de Ouroboros', 'Uma torre à deriva no céu noturno, e Omega está invocando algo.'],
  babel: ['O Dragão do Céu', 'O Trovão Branco espera no topo da Torre de Babel.'], hades: ['Garras de Hades', 'Descendo o rio Estige, até a Cidade da Estrela Cadente.'],
  one: ['O Único', 'Uma cidade sob um só governante, e o herói de capa azul que o protege.'], dragons: ['Batalha dos Dragões', 'Neve, ruínas e dois dragões sobre a cidade.'],
  kansas: ['A Casa no Kansas', 'Três andares, janelas cobertas, sal no chão.'], prison: ['A Prisão Enterrada', 'Sete voltas para baixo, sob um templo antigo.'],
  beast: ['A Besta do Kansas', 'Ela se alimenta de sofrimento, e o porto está cheio de gente.'], castle: ['Castelo Machiavelli', 'Um príncipe, uma cripta e um crânio gigante.'],
  eclipse: ['Brecha do Eclipse', 'Defenda o acampamento até o sol se apagar.'], hour: ['A Última Hora', 'Akademia. A escola na colina foi tomada, e o tempo está acabando.'],
  appelkai: ['Appel-Kai', 'Um desfile, um telhado e um único tiro.'], hunts: ['As Caçadas', 'Um mural de casos abertos: rio, mina, pântano, penhasco, neve e uma tempestade negra.'],
  frontier: ['A Fronteira', 'Radamanto segura a ponte. Sirius segura o castelo.'], cell: ['A Fera na Cela', 'Algo está chorando sob o alçapão.'],
  gadreel: ['Gadreel', 'Um anjo caído numa floresta de sangue.'], coliseum: ['Torneio do Coliseu', 'Cinco arenas, um lutador contra outro.'],
  giant: ['O Gigante Vermelho', 'Um mundo vermelho e uma armadura sem ponto fraco.'], shadow: ['O Inimigo Sombrio', 'Mamon, Azrael e quem estiver por trás deles.'],
};
writeFileSync(`${OUT}/data/chapters.json`, JSON.stringify(CHAPTERS.map(c => ({ id: c.id, name: PT[c.id]?.[0] || c.name, text: PT[c.id]?.[1] || c.text, foe: c.foe })), null, 1));
console.log(Object.keys(bosses).length, 'bosses; skipped:', failed);
await vite.close();
