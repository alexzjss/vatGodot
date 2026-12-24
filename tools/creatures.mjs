// The fighters the web game draws by code: the Beast of Kansas and the one in the cell, the Heart, Rhadamanthus, the Black Dragon
// and the creatures of The Hunts. Each body is built by the web game's own modules, posed here frame by frame, and written as a
// skinned glTF that Godot reads like any other fighter. Called by convert.mjs.
import { Document } from '@gltf-transform/core';
import { weld } from '@gltf-transform/functions';
import { writeFileSync } from 'node:fs';

const FPS = 30;

export async function creatures({ web, THREE, io, WEB, OUT }) {
  const { V, smooth, clamp, lerp } = await web('src/core/math.js');
  const { BOSSES } = await web('src/combat/bosses.js');
  const { BeastFig, STAND } = await web('src/characters/beast.js');
  const { CagedBeast, K: CAGE } = await web('src/characters/caged.js');
  const { NAMES: BNAMES, J: BJ } = await web('src/characters/beastbones.js');
  const { HeartFig, HEART } = await web('src/characters/heart.js');
  const { JudgeFig } = await web('src/characters/judge.js');
  const { Wyrm } = await web('src/characters/wyrm.js');
  const { REST } = await web('src/characters/dragon.js');
  const { Serpent } = await web('src/characters/hunts/serpent.js');
  const { Thunderbird, GOLDEN, CORRUPT } = await web('src/characters/hunts/birds.js');
  const { Piasa } = await web('src/characters/hunts/piasa.js');
  const { CELL_ATTACKS } = await web('src/combat/cell.js');
  const { SERPENT_ATTACKS } = await web('src/combat/hunts/hudson.js');
  const { BIRD_ATTACKS } = await web('src/combat/hunts/mine.js');
  const { PIASA_ATTACKS } = await web('src/combat/hunts/piasa.js');
  const { RAVEN_ATTACKS } = await web('src/combat/hunts/storm.js');

  const M4 = () => new THREE.Matrix4(), I = M4();
  const col = c => new THREE.Color(c);
  const bump = (t, a, b, c, d) => smooth(a, b, t) * (1 - smooth(c, d, t));       // up from a to b, down from c to d
  const wind = (t, hit, w = .6) => bump(t, hit - w, hit - .14, hit - .12, hit);   // drawn back before a blow
  const snap = (t, hit, tail = .5) => bump(t, hit - .12, hit, hit + .1, hit + tail);

  // ------------------------------------------------------------------ writing one skinned model
  /** M: { pos, nrm, out, color, mat, ji, wt, idx } in bind space; joints: names; ibm: matrices; clips: { name: [frame: [matrix per joint]] } */
  async function write(id, M, joints, ibm, clips, scale = 1) {
    const doc = new Document(), buf = doc.createBuffer(), scene = doc.createScene(id);
    const acc = (a, t) => doc.createAccessor().setArray(a).setType(t).setBuffer(buf);
    const trs = m => { const t = V(), q = new THREE.Quaternion(), s = V(); m.decompose(t, q, s); t.multiplyScalar(scale); return [t, q, s]; };
    const root = doc.createNode('root'); scene.addChild(root);
    const first = clips.idle[0];
    const nodes = joints.map((n, i) => { const [t, q, s] = trs(first[i]); const o = doc.createNode(n).setTranslation(t.toArray()).setRotation(q.toArray()).setScale(s.toArray()); root.addChild(o); return o; });
    const inv = new Float32Array(joints.length * 16);
    ibm.forEach((m, i) => { const x = m.clone(); x.elements[12] *= scale; x.elements[13] *= scale; x.elements[14] *= scale; x.toArray(inv, i * 16); });
    const skin = doc.createSkin('skin').setInverseBindMatrices(acc(inv, 'MAT4')); nodes.forEach(n => skin.addJoint(n)); skin.setSkeleton(nodes[0]);
    const n = M.pos.length / 3, P = Float32Array.from(M.pos, v => v * scale), C = new Uint8Array(n * 4), uv = new Float32Array(n * 2), uv2 = new Float32Array(n * 2);
    for (let i = 0; i < n; i++) {
      for (let k = 0; k < 3; k++) C[i * 4 + k] = Math.round(255 * clamp(M.color[i * 3 + k], 0, 1));
      C[i * 4 + 3] = 255; uv.set([M.out[i * 3], M.out[i * 3 + 1]], i * 2); uv2.set([M.out[i * 3 + 2], M.mat[i]], i * 2);
    }
    const prim = doc.createPrimitive().setMaterial(doc.createMaterial('body').setMetallicFactor(0).setRoughnessFactor(1))
      .setAttribute('POSITION', acc(P, 'VEC3')).setAttribute('NORMAL', acc(Float32Array.from(M.nrm), 'VEC3'))
      .setAttribute('COLOR_0', acc(C, 'VEC4').setNormalized(true)).setAttribute('TEXCOORD_0', acc(uv, 'VEC2')).setAttribute('TEXCOORD_1', acc(uv2, 'VEC2'))
      .setAttribute('JOINTS_0', acc(joints.length > 255 ? Uint16Array.from(M.ji) : Uint8Array.from(M.ji), 'VEC4')).setAttribute('WEIGHTS_0', acc(Float32Array.from(M.wt), 'VEC4'))
      .setIndices(acc(Uint32Array.from(M.idx), 'SCALAR'));
    scene.addChild(doc.createNode('body').setMesh(doc.createMesh('body').addPrimitive(prim)).setSkin(skin));
    // a joint that never leaves its first pose needs no tracks
    const moving = joints.map((_, j) => Object.values(clips).some(fr => fr.some(f => f[j].elements.some((v, k) => Math.abs(v - first[j].elements[k]) > 2e-4))));
    for (const [name, frames] of Object.entries(clips)) {
      const a = doc.createAnimation(name), time = acc(Float32Array.from(frames, (_, i) => i / FPS), 'SCALAR');
      joints.forEach((_, j) => {
        if (!moving[j]) return;
        const T = new Float32Array(frames.length * 3), R = new Int16Array(frames.length * 4), S = new Float32Array(frames.length * 3);
        let last = null;
        frames.forEach((f, i) => { const [t, q, s] = trs(f[j]); if (last && last.dot(q) < 0) q.set(-q.x, -q.y, -q.z, -q.w); last = q; t.toArray(T, i * 3); q.toArray().forEach((v, k) => R[i * 4 + k] = Math.round(v * 32767)); s.toArray(S, i * 3); });
        for (const [path, arr, type, norm] of [['translation', T, 'VEC3'], ['rotation', R, 'VEC4', true], ['scale', S, 'VEC3']]) {
          const o = acc(arr, type); if (norm) o.setNormalized(true);
          const sm = doc.createAnimationSampler().setInput(time).setOutput(o).setInterpolation('LINEAR');
          a.addSampler(sm).addChannel(doc.createAnimationChannel().setTargetNode(nodes[j]).setTargetPath(path).setSampler(sm));
        }
      });
    }
    await doc.transform(weld());
    writeFileSync(`${OUT}/fighters/${id}.glb`, await io.writeBinary(doc));
  }

  const empty = () => ({ pos: [], nrm: [], out: [], color: [], mat: [], ji: [], wt: [], idx: [] });
  function push(M, p, n, o, c, mat, ji, wt) { M.pos.push(p.x, p.y, p.z); M.nrm.push(n.x, n.y, n.z); M.out.push(o.x, o.y, o.z); M.color.push(c.r, c.g, c.b); M.mat.push(mat); M.ji.push(...ji); M.wt.push(...wt); return M.pos.length / 3 - 1; }

  // ------------------------------------------------------------------ a body made of separate meshes (rigid, or bent in groups)
  /** the meshes of a figure, each listed once: the ink hulls share the geometry and are left out */
  function meshesOf(group, skip = () => false) {
    const seen = new Set(), list = [];
    const walk = o => { if (!o.visible && o !== group) return; if (o.isMesh && !skip(o) && !seen.has(o.geometry.uuid + o.parent.uuid)) { seen.add(o.geometry.uuid + o.parent.uuid); list.push(o); } o.children.forEach(walk); };
    walk(group); return list;
  }
  /** the rigid motion that best carries the rest points onto the present ones (Horn's method) */
  function rigid(rest, now, ids) {
    const a = V(), b = V(); for (const i of ids) { a.x += rest[i * 3]; a.y += rest[i * 3 + 1]; a.z += rest[i * 3 + 2]; b.x += now[i * 3]; b.y += now[i * 3 + 1]; b.z += now[i * 3 + 2]; }
    a.divideScalar(ids.length); b.divideScalar(ids.length);
    const S = [0, 0, 0, 0, 0, 0, 0, 0, 0];
    for (const i of ids) { const p = [rest[i * 3] - a.x, rest[i * 3 + 1] - a.y, rest[i * 3 + 2] - a.z], q = [now[i * 3] - b.x, now[i * 3 + 1] - b.y, now[i * 3 + 2] - b.z]; for (let r = 0; r < 3; r++) for (let c = 0; c < 3; c++) S[r * 3 + c] += p[r] * q[c]; }
    const [xx, xy, xz, yx, yy, yz, zx, zy, zz] = S;
    const N = [[xx + yy + zz, yz - zy, zx - xz, xy - yx], [yz - zy, xx - yy - zz, xy + yx, zx + xz], [zx - xz, xy + yx, -xx + yy - zz, yz + zy], [xy - yx, zx + xz, yz + zy, -xx - yy + zz]];
    const shift = Math.max(...N.map(r => r.reduce((s, v) => s + Math.abs(v), 0))) + 1e-9;
    let q = [1, .01, .02, .03];
    for (let it = 0; it < 80; it++) { const r = N.map((row, i) => row.reduce((s, v, k) => s + v * q[k], shift * q[i])); const l = Math.hypot(...r) || 1; q = r.map(v => v / l); }
    const rot = M4().makeRotationFromQuaternion(new THREE.Quaternion(q[1], q[2], q[3], q[0]));
    return M4().makeTranslation(b.x, b.y, b.z).multiply(rot).multiply(M4().makeTranslation(-a.x, -a.y, -a.z));
  }

  /**
   * spec: { id, make() -> {fig, ...}, step(o, clip, t, dt), clips: {name: dur}, points: {name: (o) -> Vector3}, bend(mesh) -> group per vertex, paint(mesh, i) -> [color, mat] }
   */
  async function rigidBody(spec) {
    const record = (name, dur) => {
      const o = spec.make(), dt = 1 / FPS;
      for (let i = 0; i < 45; i++) spec.step(o, 'idle', i / FPS, dt);
      const list = meshesOf(o.fig.group, spec.skip);
      const frames = [], n = Math.max(2, Math.round(dur * FPS) + 1);
      for (let f = 0; f < n; f++) {
        spec.step(o, name, f / FPS, dt); o.fig.group.updateMatrixWorld(true);
        frames.push({
          m: list.map(x => x.matrixWorld.clone()), bent: list.map(x => spec.bend?.(x) ? Float32Array.from(x.geometry.attributes.position.array) : null),
          points: Object.entries(spec.points || {}).map(([, fn]) => fn(o).clone()),
        });
      }
      return { frames, list, o };
    };
    const takes = Object.fromEntries(Object.entries(spec.clips).map(([k, d]) => [k, record(k, d)]));
    const base = takes.idle, M = empty(), joints = [], binds = [], getters = [];
    base.list.forEach((mesh, mi) => {
      const g = mesh.geometry, P = g.attributes.position, N = g.attributes.normal, H = g.attributes.aSN || N, C = g.attributes.aColor, A = g.attributes.aMat, index = g.index ? Array.from(g.index.array) : Array.from({ length: P.count }, (_, i) => i);
      const groups = spec.bend?.(mesh), mirrored = mesh.matrixWorld.determinant() < 0, F = M4().makeScale(mirrored ? -1 : 1, 1, 1);
      const parts = new Map(); for (let i = 0; i < P.count; i++) { const k = groups ? groups(i) : 0; if (!parts.has(k)) parts.set(k, []); parts.get(k).push(i); }
      const rest = base.frames[0].bent[mi], jointOf = new Map();
      for (const [key, ids] of parts) {
        jointOf.set(key, joints.length); joints.push(`j${joints.length}`);
        getters.push((frames, f) => { const fr = frames[f]; const m = fr.m[mi].clone(); if (groups) m.multiply(rigid(rest, fr.bent[mi], ids)); return m.multiply(F); });
        binds.push(getters[getters.length - 1](base.frames, 0));
      }
      const at = M.pos.length / 3, nm = new THREE.Matrix3(), p = V(), n = V(), o = V();
      for (let i = 0; i < P.count; i++) {
        const j = jointOf.get(groups ? groups(i) : 0), B = binds[j].clone().multiply(F); nm.getNormalMatrix(B);
        p.fromBufferAttribute(P, i).applyMatrix4(B); n.fromBufferAttribute(N, i).applyMatrix3(nm).normalize(); o.fromBufferAttribute(H, i).applyMatrix3(nm).normalize();
        const [c, mt] = spec.paint ? spec.paint(mesh, i) : [C ? col(0).setRGB(C.getX(i), C.getY(i), C.getZ(i)) : (mesh.material.color || col('#888888')), A ? A.getX(i) : 5];
        push(M, p, n, o, c, mt, [j, 0, 0, 0], [1, 0, 0, 0]);
      }
      for (let i = 0; i < index.length; i += 3) M.idx.push(at + index[i], at + index[i + (mirrored ? 2 : 1)], at + index[i + (mirrored ? 1 : 2)]);
    });
    // named places the game asks for (hands, feet, chest)
    const names = Object.keys(spec.points || {});
    names.forEach((name, pi) => { joints.push(name); getters.push((frames, f) => M4().makeTranslation(frames[f].points[pi].x, frames[f].points[pi].y, frames[f].points[pi].z)); binds.push(getters[getters.length - 1](base.frames, 0)); });
    const clips = Object.fromEntries(Object.entries(takes).map(([k, t]) => [k, t.frames.map((_, f) => getters.map(g => g(t.frames, f)))]));
    await write(spec.id, M, joints, binds.map(b => b.clone().invert()), clips, spec.scale || 1);
    return Object.fromEntries(Object.entries(takes).map(([k, t]) => [k, +((t.frames.length - 1) / FPS).toFixed(3)]));
  }

  // ------------------------------------------------------------------ the Beast: one skinned mesh with its own skeleton
  async function beastGeo() {
    const doc = await io.read(`${WEB}/fighters/beast/model.glb`), root = doc.getRoot();
    const node = root.listNodes().find(n => n.getSkin() && n.getMesh()), skin = node.getSkin(), joints = skin.listJoints();
    const m = M4().fromArray(joints[0].getWorldMatrix()).multiply(M4().fromArray(skin.getInverseBindMatrices().getElement(0, [])));
    const prim = node.getMesh().listPrimitives()[0];
    const read = (s, size, Type = Float32Array) => { const a = prim.getAttribute(s), out = new Type(a.getCount() * size), e = []; for (let i = 0; i < a.getCount(); i++) { a.getElement(i, e); for (let k = 0; k < size; k++) out[i * size + k] = e[k]; } return out; };
    const P = read('POSITION', 3), p = V(); for (let i = 0; i < P.length; i += 3) p.fromArray(P, i).applyMatrix4(m).toArray(P, i);
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(P, 3));
    for (const [a, b, s] of [['NORMAL', 'normal', 3], ['_HULL', 'aSN', 3], ['COLOR_0', 'aColor', 3], ['_MAT', 'aMat', 1], ['_FOLD', 'aFold', 4], ['WEIGHTS_0', 'skinWeight', 4]]) g.setAttribute(b, new THREE.BufferAttribute(read(a, s), s));
    const map = joints.map(j => BNAMES.indexOf(j.getName())), S = read('JOINTS_0', 4, Uint16Array); g.setAttribute('skinIndex', new THREE.Uint16BufferAttribute(Uint16Array.from(S, i => map[i]), 4));
    g.setIndex(new THREE.BufferAttribute(Uint32Array.from(prim.getIndices().getArray()), 1));
    return g;
  }

  /** k: how much the figure shrinks its own bones (the caged one); the mesh is written at that size too, so the bind pose and the pose on screen match */
  async function beastBody(id, geo, make, scale, clips, pose, k = 1) {
    const ibm = BNAMES.map(n => M4().makeTranslation(-BJ[n][0], -BJ[n][1], -BJ[n][2]).multiply(M4().makeScale(1 / k, 1 / k, 1 / k)));
    const takes = {}, lens = {};
    let colors = null;
    for (const [name, dur] of Object.entries(clips)) {
      const F = make(geo), dt = 1 / FPS; F.pos.set(0, 0, 0); F.rig.pos.set(0, 0, 0);
      const home = F.hands.map(h => h.q.clone().set(h.s === 'L' ? 5.6 : -5.6, 0, 9.4));
      const head = [V(0, 13.2, 11), V(0, -.12, 1).normalize()];
      const run = (clip, t) => {
        Object.assign(F.want, STAND); F.speed = 6; F.air = 0;
        F.hands.forEach((h, i) => { h.q.copy(home[i]); h.pitch = 0; h.curl = .15; h.yaw = 0; h.k = 9; });
        F.head.q.copy(head[0]); F.head.e.copy(head[1]); F.head.k = 6;
        F.tails.forEach(T => { T.go = 0; });
        pose(F, clip, t, dur); F.update(dt);
      };
      for (let i = 0; i < 60; i++) run('idle', i * dt);
      colors ||= F.geo.attributes.aColor;
      const n = Math.max(2, Math.round(dur * FPS) + 1), frames = [];
      for (let f = 0; f < n; f++) { run(name, f * dt); frames.push(F.bones.map(b => b.matrixWorld.clone())); }
      takes[name] = frames; lens[name] = +((n - 1) / FPS).toFixed(3);
    }
    const a = geo.attributes, M = empty(), count = a.position.count;
    for (let i = 0; i < count; i++) {
      const mt = Math.round(a.aMat.getX(i)); // the coat's own ids, turned into the ones the toon shader knows: eyes glow
      M.pos.push(a.position.getX(i) * k, a.position.getY(i) * k, a.position.getZ(i) * k); M.nrm.push(a.normal.getX(i), a.normal.getY(i), a.normal.getZ(i));
      M.out.push(a.aSN.getX(i), a.aSN.getY(i), a.aSN.getZ(i)); M.color.push(colors.getX(i), colors.getY(i), colors.getZ(i)); M.mat.push(mt === 2 ? 7 : mt === 1 ? 1 : 5);
      M.ji.push(a.skinIndex.getX(i), a.skinIndex.getY(i), a.skinIndex.getZ(i), a.skinIndex.getW(i));
      const w = [a.skinWeight.getX(i), a.skinWeight.getY(i), a.skinWeight.getZ(i), a.skinWeight.getW(i)], s = w[0] + w[1] + w[2] + w[3] || 1; M.wt.push(...w.map(x => x / s));
    }
    M.idx = Array.from(geo.index.array);
    // the names the game asks for
    const alias = { ftL: 'toL', ftR: 'toR' }, names = BNAMES.slice();
    for (const [want, from] of Object.entries(alias)) { const i = BNAMES.indexOf(from); names[i] = want; }
    await write(id, M, names, ibm, takes, scale);
    return lens;
  }

  /** what the Beast does in each animation: `F.want` is the body, `hands[i].q` the hands (metres), `head.q/e` the head */
  function beastPose(F, clip, t, dur) {
    const W = F.want, H = F.head, [L, R] = F.hands;
    const raise = (h, hit, z = 12.5, x = null) => {             // a hand lifted high and brought down on the floor
      const up = bump(t, hit - .9, hit - .35, hit - .14, hit), k = h.s === 'L' ? 1 : -1, away = bump(t, hit - .9, hit - .5, hit + .7, hit + 1.2);
      h.q.x = lerp(h.q.x, x ?? k * 3.0, away); h.q.z = lerp(h.q.z, z, away); h.q.y = 12 * up; h.pitch = .5 * up; h.k = t > hit - .16 ? 45 : 8;
    };
    const claw = (h, hit) => {                                   // a claw that comes in low from the side
      const k = h.s === 'L' ? 1 : -1, w = bump(t, hit - .8, hit - .3, hit - .12, hit), go = smooth(hit - .14, hit + .1, t), on = bump(t, hit - .8, hit - .5, hit + .35, hit + .8);
      h.q.x = lerp(h.q.x, k * lerp(12.5, -6, go), on); h.q.z = lerp(h.q.z, 12, on); h.q.y = 4.5 * w + 1.4 * on * (1 - w); h.curl = -.1 * on; h.yaw = k * .6 * w; h.k = t > hit - .16 ? 34 : 9;
    };
    const roar = k => { H.q.set(0, 13.2 + 3.2 * k, 11 - 2.5 * k); H.e.set(0, .55 * k - .1, 1).normalize(); W.jaw = Math.max(W.jaw, k); W.ears = k; };
    const fall = k => { W.low = k; H.q.set(1.5 * k, lerp(13.2, 3.2, k), lerp(11, 13.5, k)); H.e.set(0, -.3 * k - .1, 1).normalize(); W.jaw = .5 * k; W.ears = k; L.q.x = lerp(L.q.x, 9, k); R.q.x = lerp(R.q.x, -9, k); };
    const bite = hit => { const w = wind(t, hit, .9), s = snap(t, hit, .9); W.fwd = -3 * w + 9 * s; W.low = .25 * w + .85 * s; H.q.set(0, lerp(13.2 + 2 * w, 4.0, s), lerp(11 - 3 * w, 17, s)); H.e.set(0, lerp(-.1, -.4, s), 1).normalize(); W.jaw = Math.max(w, t < hit ? s : .2 * s); H.k = t > hit - .15 ? 30 : 8; F.speed = t > hit - .2 ? 20 : 6; };
    if (clip === 'walk') { const p = t / dur * Math.PI * 2; [L, R].forEach((h, i) => { const a = p + i * Math.PI; h.q.z += Math.sin(a) * 2.2; h.q.y = Math.max(0, Math.cos(a)) * 1.6; h.k = 16; }); W.sway = Math.sin(p) * .5; }
    else if (clip === 'idle') { W.tails = .06 * Math.sin(t / dur * Math.PI * 2); }
    else if (clip === 'intro' || clip === 'phase' || clip === 'taunt') { const k = bump(t, .3, 1, dur - .8, dur - .2); roar(k); W.low = -.15 * k; W.tails = k; W.fan = 1 + .25 * k; if (clip !== 'taunt') { L.q.y = 4 * bump(t, .2, .7, .9, 1.1); } }
    else if (clip === 'die') { fall(smooth(.1, 1.6, t)); W.roll = .25 * smooth(1.2, 2.4, t); W.jaw = .5 - .4 * smooth(2.4, 3.4, t); W.tails = -.5 * smooth(1, 2.5, t); }
    else if (clip === 'broken') { fall(bump(t, 0, .5, dur - .9, dur - .1)); H.q.x += Math.sin(t * 2) * .5; }
    else if (clip === 'recoil' || clip === 'hurt') { const k = bump(t, 0, .12, .4, dur); H.q.set(0, 13.2 + 2 * k, 11 - 4 * k); H.e.set(.2 * k, .25 * k - .1, 1).normalize(); W.jaw = .6 * k; W.fwd = -3 * k; F.speed = 14; H.k = 18; }
    else if (clip === 'execHit') { const k = bump(t, 0, .15, dur - .6, dur); fall(k * .8); W.jaw = k; }
    else if (clip === 'slam') { raise(R, 1.2); W.low = .5 * bump(t, .7, 1.2, 2, 2.8); W.fwd = 3 * bump(t, .4, 1.2, 2, 2.8); }
    else if (clip === 'hammer') { raise(R, 1.1); raise(L, 1.95); W.low = .5 * bump(t, .7, 1.1, 2.6, 3.2); W.fwd = 3 * bump(t, .3, 1, 2.6, 3.2); }
    else if (clip === 'swipe') { claw(R, 1.2); claw(L, 2.05); W.low = .7 * bump(t, .4, 1, 2.3, 2.9); W.fwd = 3 * bump(t, .4, 1, 2.3, 2.9); }
    else if (clip === 'swipes') { if (t < 1.7) claw(R, 1.1); else claw(R, 2.34); if (t < 2.45) claw(L, 1.72); else claw(L, 3.18); W.low = .7 * bump(t, .3, .9, 3.5, 4.1); W.fwd = 3 * bump(t, .3, .9, 3.5, 4.1); }
    else if (clip === 'bite') bite(1.3);
    else if (clip === 'lunge') bite(1.2);
    else if (clip === 'pounce') { const c = bump(t, 0, .5, .55, .8), air = bump(t, .55, .9, 1.2, 1.45), land = snap(t, 1.45, .7); W.low = c + .8 * land; W.arch = c; [L, R].forEach(h => { h.q.y = 6 * air; h.q.z += 3 * air; h.k = 20; }); W.jaw = air; F.air = air * 2; }
    else if (clip === 'sweep' || clip === 'lash') { const u = smooth(.9, 1.9, t), on = bump(t, .2, .8, 2.0, 2.7); W.low = .6 * on; W.sway = 2.5 * Math.sin(u * Math.PI * 2) * on; W.tails = -.35 * on; W.fan = 1 + .9 * on;
      F.tails.forEach((T, i) => { if (on < .02) return; T.path ||= [V(), V(), V(), V()]; const a = lerp(2.6, -2.6, u) + (i - 4) * .09; T.go = on; T.speed = 8; T.path[0].copy(T.P[0]); T.path[1].set(Math.sin(a) * 12, 9, -10); T.path[2].set(Math.sin(a) * 26, 3, lerp(-6, 8, Math.cos(a) * .5 + .5)); T.path[3].set(Math.sin(a) * 24, 1.2 + i * .4, Math.cos(a) * 20); }); }
    else if (clip === 'spears') { const up = bump(t, .1, 1, 3.6, 4.4); W.tails = up; W.low = .6 * up; W.arch = .5 * up; W.fan = 1 - .2 * up; F.tails.forEach((T, i) => { const slot = [4, 2, 6, 3, 5].indexOf(i); if (slot < 0) return; const hit = 1.15 + slot * .42, k = bump(t, hit - .7, hit - .3, hit + .15, hit + .6); if (k < .02) return; T.path ||= [V(), V(), V(), V()]; T.go = k; T.speed = 9; const x = (slot - 2) * 5, down = smooth(hit - .15, hit, t); T.path[0].copy(T.P[0]); T.path[1].set(x * .5, 24, -8); T.path[2].set(x, 22, 8); T.path[3].set(x, lerp(17, .8, down), 12); }); }
    else if (clip === 'ray' || clip === 'cry' || clip === 'pulse') { const g = bump(t, 0, 1, 1.15, 1.35), s = bump(t, 1.15, 1.4, dur - .8, dur - .2); H.q.set(0, 13.2 + 2.5 * g - 4 * s, 11 - 3 * g + 4 * s); H.e.set(0, .5 * g - .35 * s, 1).normalize(); W.jaw = Math.max(g * .4, s); W.ears = g + s; W.low = .5 * s; W.tails = g + s; }
    else if (clip === 'mist') { const on = bump(t, .3, 1.5, 4.6, 6); W.low = .8 * on; W.tails = on; W.fan = 1 + .6 * on; W.sway = 1.5 * Math.sin(t * 2.4) * on; claw(R, 5.05); }
    else if (clip === 'reap') { claw(R, 1.3); claw(L, 1.3); roar(bump(t, 0, .4, .9, 1.1)); W.low = .5; }
  }

  // ------------------------------------------------------------------ the attack tables in the format the game reads
  const strip = a => { const o = {}; for (const [k, v] of Object.entries(a)) if (k !== 'run' && k !== 'cues' && k !== 'dur') o[k] = v; return o; };
  const table = (src, plans = {}, over = {}) => Object.fromEntries(Object.entries(src).map(([k, a]) => [k, { ...strip(a), ...(plans[k] ? { plan: plans[k] } : {}), ...(over[k] || {}) }]));
  const P = (t, dmg, o = {}) => ({ t, kind: 'p', dmg, hand: 'R', s: { type: 'arc', r: 6.5, a: 75 }, ...o });
  const RED = (t, dmg, r, o = {}) => ({ t, kind: 'r', dmg, s: { type: 'circle', r }, heavy: 1, ...o });
  const zone = (t, o) => [t, 'zone', { at: 'foe', ...o }];
  const KEEP = { idle: 3, walk: 1.2, intro: 3, die: 4.5, broken: 4, recoil: 1.2, phase: 2.8, execHit: 1.5, taunt: 2 };
  const bosses = {};
  const entry = (id, info, clips, attacks) => { bosses[id] = { name: BOSSES[id].name, title: BOSSES[id].title, arena: BOSSES[id].arena, big: !!BOSSES[id].big, hp: info.hp, color: BOSSES[id].warm || '#ffc8a0', phases: (BOSSES[id].phases || []).map(p => p[1] || p[0]), clips, attacks, then: info.then || [], tune: {}, ...(info.extra || {}) }; console.log(id, Object.keys(clips).length, 'animations'); };

  // ---- the Beast and the Beast in the cell ----
  const geo = await beastGeo();
  {
    const atk = {
      slam: { hits: [RED(1.2, 22, 4.2)], range: [0, 9], w: [3, 2, 1.6], center: 0 },
      hammer: { hits: [RED(1.1, 16, 4.0), RED(1.95, 20, 4.2)], rings: [{ t: 2.0, v: 10, max: 17 }], range: [0, 9], w: [0, 2.2, 2] },
      swipe: { hits: [P(1.2, 15), P(2.05, 21, { hand: 'L', fin: 1, heavy: 1 })], range: [0, 9], w: [3, 2.4, 2] },
      swipes: { hits: [P(1.1, 13), P(1.72, 13, { hand: 'L' }), P(2.34, 13), P(3.18, 22, { hand: 'L', fin: 1, heavy: 1 })], range: [0, 9], w: [0, 1.2, 2] },
      bite: { hits: [{ t: 1.3, kind: 'r', dmg: 24, s: { type: 'arc', r: 10, a: 24 }, heavy: 1 }], tellAt: .3, range: [3, 14], w: [2.2, 2, 1.8] },
      sweep: { hits: [{ t: 1.45, kind: 'r', dmg: 18, s: { type: 'circle', r: 11 }, heavy: 1 }], range: [0, 12], w: [1.8, 1.8, 1.6], plan: [[.45, 'ring', { v: 9, max: 16, col: 'fire', delay: .9 }]] },
      spears: { hits: [], range: [0, 30], w: [1.8, 2, 1.6], plan: [1.15, 1.57, 1.99, 2.41, 3.18].map(t => zone(t - .85, { r: 1.9, delay: .85, dmg: 15, col: 'blood', lead: .3 })) },
      pounce: { hits: [RED(1.45, 22, 5)], leap: [.55, 1.45], tellAt: .45, range: [5, 30], w: [1, 1.5, 1.3] },
      mist: { hits: [P(5.05, 24, { fin: 1, heavy: 1, s: { type: 'arc', r: 9, a: 90 } })], range: [0, 30], w: [0, 1.7, 1.6], plan: [[.3, 'vanish', {}], [1.4, 'scatter', { n: 5, near: true, r: 2, delay: .9, dmg: 14, col: 'blood' }], [2.6, 'scatter', { n: 5, near: true, r: 2, delay: .9, dmg: 14, col: 'blood' }], [4.0, 'appear', { behind: true }]] },
      reap: { hits: [RED(1.3, 26, 8)], range: [0, 9], w: [0, 0, 1.4] },
      ray: { hits: [], range: [0, 30], w: [0, 1.8, 2], plan: [[.6, 'lines', { through: 'foe', from_boss: true, w: 2.4, delay: .8, dmg: 24, col: 'fire' }], [1.8, 'lines', { through: 'foe', from_boss: true, w: 2.4, delay: .7, dmg: 24, col: 'fire' }]] },
    };
    const durs = { slam: 3.0, hammer: 3.4, swipe: 3.0, swipes: 4.2, bite: 3.0, sweep: 2.9, spears: 4.4, pounce: 2.6, mist: 6.0, reap: 2.8, ray: 3.6 };
    const lens = await beastBody('beast', geo, g => new BeastFig(g), .42, { ...KEEP, die: 5, ...durs }, beastPose);
    entry('beast', { hp: 9000, then: ['heart'], extra: { heavy: true, speed: 1.8 } }, lens, atk);
  }
  {
    const atk = table(CELL_ATTACKS, { cry: [[1.35, 'ring', { v: 9, max: 14, dmg: 10, col: 'gold' }], [2.35, 'ring', { v: 9, max: 14, dmg: 10, col: 'gold' }]] });
    const lens = await beastBody('cell', geo, g => { const f = new CagedBeast(g); f.hook = () => V(); return f; }, 1, { ...KEEP, swipe: 2.2, bite: 2.1, lunge: 2.2, pounce: 2.5, lash: 2.4, cry: 3.2 }, beastPose, CAGE);
    entry('cell', { hp: 5200, then: ['sick_thomas', 'sick_shinkai', 'sick_mikhail'] }, lens, atk);
  }

  // ---- the Heart: a body that does not walk ----
  {
    const make = () => {
      const fig = new HeartFig(), shift = HEART.clone().setY(0);
      const paint = (g, fn) => { const p = g.attributes.position, c = new Float32Array(p.count * 3), m = new Float32Array(p.count), v = V(); for (let i = 0; i < p.count; i++) { v.fromBufferAttribute(p, i); const [k, mt] = fn(v, i); c.set([k.r, k.g, k.b], i * 3); m[i] = mt; } g.setAttribute('aColor', new THREE.BufferAttribute(c, 3)); g.setAttribute('aMat', new THREE.BufferAttribute(m, 1)); };
      const vein = (v, a, b) => Math.abs(Math.sin(v.x * a + Math.sin(v.y * b) * 2) + Math.cos(v.z * a * 1.3 + v.y)) < .16;
      paint(fig.core.geometry, v => vein(v, 3.1, 2.3) ? [col('#ff4a18'), 7] : [col('#4a0610'), 5]);
      fig.roots.forEach(r => paint(r.m.geometry, v => vein(v, 4.3, 5.1) ? [col('#e03210'), 7] : [col('#380412'), 5]));
      fig.group.position.copy(shift).negate(); fig.core.position.copy(HEART);
      return { fig, shift };
    };
    const step = (o, clip, t) => {
      const { fig } = o, d = o.dur || 3, beat = Math.exp(-((t % 1.15) * 9)) + .7 * Math.exp(-Math.abs((t % 1.15) - .24) * 16);
      let swell = 1 + beat * .09, low = 0;
      const lash = [0, 0, 0];
      if (clip === 'lash') { lash[2] = snap(t, 1.15, .6); lash[0] = snap(t, 2.0, .6); }
      if (clip === 'thrash') { lash[2] = snap(t, 1.0, .5); lash[0] = snap(t, 1.55, .5); lash[1] = snap(t, 2.6, .7); }
      if (clip === 'pulse') swell += .5 * bump(t, .2, 1.3, 1.4, 1.8);
      if (clip === 'veins') swell += .18 * bump(t, 0, .3, 2.0, 2.6);
      if (clip === 'intro' || clip === 'phase') swell += .3 * bump(t, .2, 1.2, 1.6, 2.4);
      if (clip === 'recoil' || clip === 'execHit') swell -= .18 * bump(t, 0, .1, .3, .9);
      if (clip === 'broken') low = 1.6 * bump(t, 0, .5, 3.2, 3.9);
      if (clip === 'die') { low = 2.4 * smooth(.2, 2.4, t); swell *= 1 - .75 * smooth(1.2, 3.8, t); }
      fig.core.scale.set(swell, swell * 1.18, swell * .95); fig.core.position.set(HEART.x, HEART.y - low, HEART.z); fig.core.rotation.y = Math.sin(t * .8) * .25;
      fig.roots.forEach((r, i) => { const base = r.curve.points[0]; const w = bump(t, 0, .4, d, d + 1) * 0, k = lash[i]; r.m.position.set(0, 0, k * 4.2 + w); r.m.scale.set(1, 1 + .35 * k - (clip === 'die' ? .6 * smooth(1, 3, t) : 0), 1); r.m.rotation.x = -.02 * Math.sin(t * 1.7 + i) - .08 * beat * .3; });
      fig.group.updateMatrixWorld(true);
    };
    const tip = i => o => o.fig.roots[i].m.localToWorld(o.fig.roots[i].curve.getPoint(.45));
    const durs = { lash: 3.0, thrash: 3.6, pulse: 3.4, veins: 3.4 };
    const lens = await rigidBody({ id: 'heart', scale: .8, make, step, clips: { ...KEEP, die: 4, ...durs }, points: { chest: o => o.fig.core.getWorldPosition(V()), haR: tip(2), haL: tip(0), ftR: tip(1), ftL: tip(1) } });
    const far = (t, dmg, hand, o = {}) => ({ t, kind: 'p', dmg, hand, s: { type: 'circle', r: 40 }, ...o });
    entry('heart', { hp: 3000, extra: { heavy: true, speed: 0 } }, lens, {
      lash: { hits: [far(1.15, 16, 'R'), far(2.0, 20, 'L', { fin: 1, heavy: 1 })], range: [0, 40], w: [3] },
      thrash: { hits: [far(1.0, 13, 'R'), far(1.55, 13, 'L'), far(2.6, 22, 'R', { fin: 1, heavy: 1 })], range: [0, 40], w: [2] },
      pulse: { hits: [], rings: [{ t: 1.4, v: 10, max: 30 }], range: [0, 40], w: [2] },
      veins: { hits: [], range: [0, 40], w: [2], plan: [.2, .8, 1.4].map(t => zone(t, { r: 2.3, delay: .9, dmg: 14, col: 'blood', lead: .25 })) },
    });
  }

  // ---- Rhadamanthus: the colossus of the bridge ----
  {
    const make = () => { const fig = new JudgeFig(); fig.pos.set(0, 3.5, 0); return { fig }; };
    const step = (o, clip, t, dt) => {
      const F = o.fig, W = F.want; Object.assign(W, { fwd: 0, low: 0, sway: 0, wings: .25, roar: 0, sink: 0 }); F.speed = 6; F.look.set(0, 0, 14);
      const [L, R] = F.hands;
      F.hands.forEach(h => { const k = h.s === 'L' ? 1 : -1; h.q.set(k * 8.5, 1.5, 6); h.pitch = 0; h.yaw = 0; h.k = 8; });
      const raise = (h, hit) => { const k = h.s === 'L' ? 1 : -1, up = bump(t, hit - 1.0, hit - .4, hit - .14, hit), on = bump(t, hit - 1.0, hit - .6, hit + .9, hit + 1.5); h.q.x = lerp(h.q.x, k * 3, on); h.q.z = lerp(h.q.z, 10, on); h.q.y = lerp(h.q.y, 0, on) + 15 * up; h.k = t > hit - .16 ? 40 : 7; };
      const claw = (h, hit) => { const k = h.s === 'L' ? 1 : -1, w = bump(t, hit - .9, hit - .35, hit - .12, hit), go = smooth(hit - .14, hit + .1, t), on = bump(t, hit - .9, hit - .5, hit + .4, hit + .9); h.q.x = lerp(h.q.x, k * lerp(13, -6, go), on); h.q.z = lerp(h.q.z, 10, on); h.q.y = lerp(h.q.y, 1, on) + 6 * w; h.yaw = k * .7 * w; h.k = t > hit - .16 ? 34 : 8; };
      const open = k => { W.wings = lerp(.25, 1, k); W.roar = k; F.hands.forEach(h => { const s = h.s === 'L' ? 1 : -1; h.q.y += 11 * k; h.q.x += s * 3 * k; }); };
      const fall = k => { W.low = k; W.wings = lerp(W.wings, 0, k); F.hands.forEach(h => { h.q.y = lerp(h.q.y, 0, k); h.q.z = lerp(h.q.z, 9, k); }); F.look.set(0, lerp(0, -20, k), 14); };
      if (clip === 'idle') { W.wings = .25 + .08 * Math.sin(t / 3 * Math.PI * 2); }
      else if (clip === 'walk') { W.sway = Math.sin(t / 1.2 * Math.PI * 2) * .6; }
      else if (clip === 'intro' || clip === 'phase' || clip === 'taunt') open(bump(t, .2, 1.1, 1.8, 2.7));
      else if (clip === 'die') { fall(smooth(.2, 1.8, t)); W.sink = 4 * smooth(1.5, 4.5, t); }
      else if (clip === 'broken') fall(bump(t, 0, .6, 3.1, 3.9));
      else if (clip === 'recoil' || clip === 'hurt') { W.low = -.3 * bump(t, 0, .12, .3, 1); W.roar = .6 * bump(t, 0, .12, .3, 1); }
      else if (clip === 'execHit') fall(bump(t, 0, .15, .9, 1.5) * .9);
      else if (clip === 'slam') { W.low = .35; raise(R, 1.35); }
      else if (clip === 'hammer') { W.low = .45; raise(R, 1.2); raise(L, 2.25); }
      else if (clip === 'swipe') { W.low = .3; claw(R, 1.25); claw(L, 2.2); }
      else if (clip === 'swipes') { W.low = .3; if (t < 2.2) claw(R, 1.15); else claw(R, 3.0); claw(L, 1.85); }
      else if (clip === 'quake') { W.low = .4 * bump(t, 1.1, 1.35, 2.3, 3); raise(R, 1.35); raise(L, 1.35); }
      else if (clip === 'sentence' || clip === 'verdict') { W.roar = .4 * bump(t, .1, .5, 2.2, 2.8); R.q.y += 12 * bump(t, .1, .6, 2.4, 3); R.q.z += 3 * bump(t, .1, .6, 2.4, 3); }
      else if (clip === 'echoes' || clip === 'bird') open(bump(t, .1, .8, 1.6, 2.4));
      F.update(dt);
    };
    const durs = { slam: 3.2, hammer: 4.2, swipe: 3.4, swipes: 4.4, sentence: 3.4, quake: 3.0, echoes: 3.6, verdict: 3.2, bird: 3.4 };
    const at = n => o => o.fig.joints[n].clone();
    const lens = await rigidBody({ id: 'rhadamanthus', scale: .38, make, step, clips: { ...KEEP, die: 5, ...durs }, points: { chest: at('chest'), haL: at('haL'), haR: at('haR'), ftL: at('foL'), ftR: at('foR') } });
    entry('rhadamanthus', { hp: 8200, extra: { heavy: true, speed: 0 } }, lens, {
      slam: { hits: [], range: [0, 40], w: [3, 2, 1.5], plan: [zone(.35, { r: 3.2, delay: 1.0, dmg: 22, col: 'shade' })] },
      hammer: { hits: [], range: [0, 40], w: [1, 2, 2], plan: [zone(.2, { r: 2.9, delay: 1.0, dmg: 18, col: 'shade' }), zone(1.25, { r: 2.9, delay: 1.0, dmg: 22, col: 'shade', lead: .4 })] },
      swipe: { hits: [P(1.25, 14, { s: { type: 'circle', r: 40 } }), P(2.2, 20, { hand: 'L', fin: 1, heavy: 1, s: { type: 'circle', r: 40 } })], range: [0, 9], w: [3, 2, 2] },
      swipes: { hits: [P(1.15, 12, { s: { type: 'circle', r: 40 } }), P(1.85, 12, { hand: 'L', s: { type: 'circle', r: 40 } }), P(3.0, 22, { fin: 1, heavy: 1, s: { type: 'circle', r: 40 } })], range: [0, 9], w: [0, 2, 2] },
      sentence: { hits: [], range: [0, 40], w: [2, 2, 2], plan: [0, 1, 2, 3, 4].map(i => zone(.3 + i * .45, { r: 1.8, delay: .9, dmg: 15, col: 'shade', lead: .25 })) },
      quake: { hits: [], rings: [{ t: 1.4, v: 10, max: 26 }], range: [0, 40], w: [0, 1.6, 2], plan: [zone(.35, { r: 3.6, delay: 1.0, dmg: 20, col: 'rock' })] },
      echoes: { hits: [], range: [0, 40], w: [1.6, 2, 2], plan: [[.7, 'shots', { around: 4, v: 10, hold: .7, dmg: 12, col: 'shade', size: 1.6 }], [2.3, 'shots', { around: 5, v: 11, hold: .7, dmg: 12, col: 'shade', size: 1.4 }]] },
      verdict: { hits: [], range: [0, 40], w: [1.2, 1.4, 1.6], plan: [.6, 1.3, 2.0].map(t => [t, 'lines', { through: 'foe', from_boss: true, w: 1.3, delay: .7, dmg: 16, col: 'gold' }]) },
      bird: { hits: [], range: [0, 40], w: [0, 1.6, 2], plan: [[.4, 'lines', { through: 'foe', angles: [1.2], w: 2.6, delay: 1.0, dmg: 22, col: 'shade' }], [1.8, 'lines', { through: 'foe', angles: [-1.2], w: 2.6, delay: .9, dmg: 22, col: 'shade' }]] },
    });
  }

  // ---- the creatures of The Hunts: they read the boss they belong to ----
  const creature = async (id, build, src, clips, points, plans, hp, extra = {}) => {
    const make = () => { const fig = build(); const B = { st: 'idle', aid: '', at: 0, t: 0, alt: 0, airY: 0, phase: 0, yaw: 0, pos: V(), vel: V(), C: { clips: Object.fromEntries(Object.entries(clips.durs).map(([k, d]) => [k, { dur: d }])) } }; fig.boss = B; return { fig, B }; };
    const step = (o, clip, t, dt) => {
      const B = o.B, attack = clips.attacks.includes(clip);
      B.st = attack ? 'attack' : clip === 'die' ? 'dying' : clip === 'broken' || clip === 'execHit' ? 'broken' : clip === 'recoil' || clip === 'hurt' ? 'recoil' : clip === 'phase' || clip === 'intro' || clip === 'taunt' ? 'phase' : 'idle';
      B.aid = attack ? clip : ''; B.at = t; B.t = t; o.fig.update(dt);
    };
    const durs = { ...KEEP, ...clips.durs };
    const at = n => o => o.fig.at(n, V());
    const lens = await rigidBody({ id, make, step, clips: durs, points: Object.fromEntries(points.map(([want, from]) => [want, at(from)])), bend: extra.bend, skip: extra.skip, scale: extra.scale });
    entry(id, { hp, extra: extra.info }, lens, table(src, plans));
  };
  const HANDS = [['chest', 'chest'], ['haL', 'head'], ['haR', 'head'], ['ftL', 'chest'], ['ftR', 'chest']];
  const CLAWS = [['chest', 'chest'], ['haL', 'haL'], ['haR', 'haR'], ['ftL', 'ftL'], ['ftR', 'ftR']];
  await creature('serpent', () => new Serpent(), SERPENT_ATTACKS, { attacks: Object.keys(SERPENT_ATTACKS), durs: { bite: 1.8, twin: 2.4, wave: 2.3, coil: 2.6, spit: 2.6, dive: 2.6 } }, HANDS, {
    coil: [[.3, 'circle', { n: 10, around: 3.0, r: 1.2, delay: 1.1, dmg: 14, col: 'frost' }]],
    spit: [.8, 1.35, 1.9].map(t => [t, 'shots', { yaws: [-.25, 0, .25], v: 12, dmg: 10, col: 'frost', size: 1.2 }]),
    dive: [[.45, 'vanish', {}], [1.0, 'appear', { behind: false }]],
  }, 6000);
  const birdPlan = { gust: [[1.05, 'pull', { time: .5, v: -5, col: 'white' }]], storm: [0, 1, 2, 3].map(i => zone(.55 + i * .22, { r: 1.7, delay: .8, dmg: 14, col: 'bolt', lead: .3 })) };
  await creature('thunder', () => new Thunderbird(GOLDEN), BIRD_ATTACKS, { attacks: Object.keys(BIRD_ATTACKS), durs: { swoop: 1.9, talons: 2.7, gust: 2.0, storm: 1.6, dive: 2.3 } }, CLAWS, birdPlan, 6400);
  await creature('raven', () => new Thunderbird(CORRUPT, 1.02), RAVEN_ATTACKS, { attacks: Object.keys(RAVEN_ATTACKS), durs: { swoop: 1.9, talons: 2.7, gust: 2.0, storm: 1.8, dive: 2.3, lanes: 4.0 } }, CLAWS, {
    ...birdPlan, storm: [0, 1, 2, 3, 4].map(i => zone(.55 + i * .2, { r: 1.7, delay: .8, dmg: 15, col: 'blood', lead: .3 })),
    lanes: [0, 1, 2, 3, 4].map(i => [.9 + i * .5, 'lines', { through: 'foe', angles: [i * 2.4], w: 1.5, delay: .85, dmg: 16, col: 'blood' }]),
  }, 8200);
  /** the dragon's body follows a spine and its wings fold: each row and each half of a wing is carried as one piece */
  const dragonBend = dragon => mesh => {
    if (mesh.geometry === dragon.body) { const rows = dragon.rows; return i => { for (const r of rows) if (i >= r.b && i < r.b + r.n * 53) return `${r.b}:${Math.floor((i - r.b) / r.n / 2)}`; return 'x'; }; }
    if (dragon.wings.includes(mesh.geometry)) { const F = dragon.wingRest; return i => F[i * 3] <= 1.75 ? 'in' : 'out'; }
    return null;
  };
  {
    let current = null;
    await creature('piasa', () => { const f = new Piasa(); current = f; return f; }, PIASA_ATTACKS, { attacks: Object.keys(PIASA_ATTACKS), durs: { bite: 1.9, claws: 2.4, whip: 2.0, gore: 2.1, gust: 2.4, dive: 2.3, soar: 3.0 } }, HANDS, {
      whip: [[.5, 'ring', { v: 9, max: 9, dmg: 8, col: 'fire', delay: .6 }]],
      soar: [.5, 1.1, 1.7].map(t => [t, 'scatter', { n: 5, near: true, r: 1.8, delay: 1.0, dmg: 14, col: 'fire' }]),
      gust: [[1.15, 'pull', { time: .6, v: -5, col: 'white' }]],
    }, 7600, { bend: m => dragonBend(current.wy)(m) });
  }
  // ---- the Black Dragon: it has no table of its own on the web, where it is fought from the back of the white one ----
  {
    const POSES = {
      bite: [[0, {}], [.7, { reach: -.45, np: 24, jaw: 1, pitch: -14 }], [1.0, { reach: .7, np: -22, jaw: .1, pitch: 14, fwd: 1 }], [1.6, {}]],
      claws: [[0, {}], [.65, { pitch: -26, legs: 1, y: .6, flap: 1.5 }], [.9, { pitch: 12, legs: -.3, y: -.6, jaw: 1 }], [1.3, { pitch: -22, legs: .8, y: .4 }], [1.6, { pitch: 14, legs: -.3, y: -.6 }], [2.3, {}]],
      gale: [[0, {}], [.7, { lift: .55, pitch: -24, flap: .2 }], [1.1, { lift: -.45, flap: 1.6, jaw: .6 }], [1.55, { lift: .5 }], [1.9, { lift: -.45, flap: 1.6 }], [2.6, {}]],
      breath: [[0, {}], [.8, { np: 30, reach: -.35, jaw: .3, pitch: -18 }], [1.15, { np: -8, reach: .5, jaw: 1, pitch: 8, hp: 6 }], [2.4, { np: -10, reach: .5, jaw: 1, ny: 14 }], [3.0, {}]],
      dive: [[0, {}], [.5, { y: 2.2, pitch: -30, flap: 1.6 }], [1.2, { y: 2.6, tuck: .9, pitch: 24 }], [1.55, { y: -.7, legs: .9, pitch: 12, jaw: 1 }], [2.3, {}]],
      intro: [[0, {}], [.9, { np: 34, jaw: 1, lift: .4, pitch: -20 }], [2.2, { np: 30, jaw: 1, lift: .3, pitch: -16 }], [3, {}]],
      die: [[0, {}], [1.4, { y: -1.0, flap: .05, lift: -.34, pitch: 8, np: -28, hp: 16, jaw: .7, tuck: .9 }], [4.5, { y: -1.15, flap: 0, lift: -.4, pitch: 6, np: -34, hp: 20, jaw: .2, roll: 14, tuck: .9 }]],
      broken: [[0, {}], [.5, { y: -.95, flap: .08, fold: .6, np: -20, hp: 14, ny: 26, jaw: .6, tuck: .9 }], [3.2, { y: -.95, flap: .08, fold: .6, np: -22, hp: 14, ny: -20, jaw: .6, tuck: .9 }], [4, {}]],
      recoil: [[0, {}], [.12, { pitch: -28, np: 30, jaw: 1, flap: 1.8 }], [1.2, {}]],
    };
    POSES.phase = POSES.intro; POSES.taunt = POSES.intro; POSES.execHit = POSES.recoil;
    const at = (clip, t) => { const K = POSES[clip] || [[0, {}]]; let i = 0; while (i < K.length - 1 && K[i + 1][0] <= t) i++; const [t0, a] = K[i], [t1, b] = K[i + 1] || K[i], u = t1 > t0 ? smooth(t0, t1, t) : 0; const o = {}; for (const n in REST) o[n] = lerp(a[n] ?? REST[n], b[n] ?? REST[n], u); return o; };
    let current = null;
    const make = () => { const parent = new THREE.Group(), fig = new Wyrm(parent, 1.9); fig.group.visible = true; fig.seat.visible = false; fig.snap = true; current = fig; return { fig }; };
    const step = (o, clip, t, dt) => { const F = o.fig, p = at(clip, t); if (clip === 'walk') p.y = Math.sin(t / 1.2 * Math.PI * 2) * .2; if (clip === 'idle') p.ny = Math.sin(t / 3 * Math.PI * 2) * 12; F.fly(dt, V(0, 1.3, -.4), 0, p, 16, 2 * Math.PI / 1.0 * clamp(p.flap, .3, 1.6)); };
    const dur = { bite: 1.6, claws: 2.3, gale: 2.6, breath: 3.0, dive: 2.3 };
    const spot = n => o => o.fig.at(n, V());
    const lens = await rigidBody({ id: 'wyrm', make, step, clips: { ...KEEP, die: 4.5, ...dur }, bend: m => dragonBend(current)(m), points: { chest: spot('body'), haL: spot('clawL'), haR: spot('clawR'), ftL: spot('clawL'), ftR: spot('clawR'), head: spot('head') } });
    entry('wyrm', { hp: 11500, extra: { heavy: true } }, lens, {
      bite: { hits: [{ t: 1.0, kind: 'p', dmg: 19, hand: 'R', s: { type: 'arc', r: 6.4, a: 40 }, heavy: 1 }], moves: [[.55, 1.0, 4.0, 14]], range: [0, 11], w: [3, 3, 2] },
      claws: { hits: [P(.9, 12, { s: { type: 'arc', r: 5.4, a: 80 } }), P(1.6, 19, { hand: 'L', fin: 1, heavy: 1, s: { type: 'arc', r: 5.6, a: 80 } })], moves: [[.5, .9, 3.4, 11], [1.25, 1.6, 3.4, 11]], range: [0, 11], w: [3, 3, 2] },
      gale: { hits: [], rings: [{ t: 1.1, v: 10, max: 22 }, { t: 1.9, v: 11, max: 22 }], range: [0, 30], w: [1.6, 2, 2], plan: [[1.1, 'pull', { time: .7, v: -6, col: 'white' }]] },
      breath: { hits: [], range: [3, 30], w: [1.8, 2, 2.4], plan: [[.3, 'cone', { r: 13, a: 24, delay: .9, dmg: 22, col: 'fire' }], [1.6, 'lines', { through: 'foe', from_boss: true, w: 2.2, delay: .7, dmg: 18, col: 'fire' }]] },
      dive: { hits: [RED(1.55, 22, 4.4)], leap: [.45, 1.55], rings: [{ t: 1.57, v: 10, max: 16 }], range: [4, 30], w: [1.4, 2, 2], tellAt: .6 },
    });
  }
  return bosses;
}
