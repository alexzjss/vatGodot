// The open world of the web game (combat/wild/bosses.js): what lives there (w_*), Satã, the Mamon of the walled city, and `wild`
// itself, which is a lead with nobody to hit and so becomes the run of all those fights. Called by convert.mjs.
import { readFileSync } from 'node:fs';
import sharp from 'sharp';

/** the web game has one ground for all of them; here each takes an arena that suits it */
const ARENA = {
  w_wraith: 'woods', w_hollow: 'blackwood', w_rime: 'snow', w_frozen: 'icemine', w_fiend: 'gate', w_butcher: 'village', w_keeper: 'crypt',
  w_knight: 'pass', w_antler: 'bloodwood', w_demon: 'dungeon', w_lord: 'throne', sata: 'blaze', mamonwild: 'city',
};
/** whose attack table (and hazards) each one borrows: its own tuning is laid over theirs */
const LIKE = {
  w_wraith: 'square', w_hollow: 'hooded', w_rime: 'camp', w_frozen: 'muster', w_fiend: 'muster', w_butcher: 'headsman', w_keeper: 'headsman',
  w_knight: 'royal', w_antler: 'claw', w_demon: 'claw', w_lord: 'royal', sata: 'shade', mamonwild: 'mamon',
};
const KEEP = ['idle', 'walk', 'intro', 'die', 'broken', 'recoil', 'phase', 'execHit', 'taunt', 'hurt'];

/** the body and the amount of it each one is tinted with on the web (combat/wild/foes.js) */
function tints(web) {
  const src = readFileSync(`${web}/src/combat/wild/foes.js`, 'utf8');
  return Object.fromEntries([...src.matchAll(/^\s*(w_\w+): \{ body: '\w+', tint: \[([^\]]+)\]/gm)].map(m => [m[1], m[2].split(',').map(Number)]));
}

/** the same mix as the web game's shader: baked into the vertex colours, and into the picture where there is one (the face) */
async function tint(meshes, [r, g, b, a]) {
  const mix = (c, to) => { const k = (c[0] * .4 + c[1] * .45 + c[2] * .15) * 1.7 + .05; return to.map((t, i) => c[i] + (t * k - c[i]) * a); };
  const lin = v => v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4, srgb = v => v <= .0031308 ? v * 12.92 : 1.055 * v ** (1 / 2.4) - .055;
  for (const m of meshes) {
    if (m.name === 'weapon') continue;
    if (m.image) { // the shader reads the picture instead of the vertex colours
      const { data, info } = await sharp(m.image.data).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
      for (let i = 0; i < data.length; i += 4) mix([0, 1, 2].map(c => lin(data[i + c] / 255)), [r, g, b]).forEach((v, c) => data[i + c] = Math.round(255 * Math.min(1, srgb(v))));
      m.image = { data: new Uint8Array(await sharp(data, { raw: info }).webp({ quality: 92 }).toBuffer()), mime: 'image/webp' };
    } else if (m.C) for (let i = 0; i < m.C.length; i += 3) m.C.set(mix(m.C.subarray(i, i + 3), [r, g, b]), i);
  }
}

/** Satã's black plate. The pieces are built by the web game's own lines; each one hangs from a single bone */
async function plates({ web, THREE, WEB, D, BONES }) {
  const src = readFileSync(`${WEB}/src/combat/wild/bosses.js`, 'utf8');
  const from = src.indexOf("INK = '#15121c'"), to = src.indexOf('const { mergeGeometries }');
  if (from < 0 || to < 0) throw new Error('samurai() changed');
  const V = (x, y, z) => new THREE.Vector3(x, y, z), stub = { group: {}, u: { uTint: { value: { set() {} } } } };
  const lists = new Function('D', 'f', 'V', 'THREE', `const ${src.slice(from, to)}; return { head, upL: sl, upR: sr, hips: hip };`)({ J: {} }, stub, V, THREE);
  const { prep } = await web('src/render/cel.js');
  return Object.entries(lists).map(([bone, list]) => {
    const P = [], N = [], C = [], mat = [], j = D.J[bone];
    for (const [geo, color, matrix, kind] of list) {
      const g = prep(geo.applyMatrix4(matrix), color, kind), p = g.attributes.position;
      for (let i = 0; i < p.count; i++) {
        P.push(p.getX(i) + j.x, p.getY(i) + j.y, p.getZ(i) + j.z); N.push(g.attributes.normal.getX(i), g.attributes.normal.getY(i), g.attributes.normal.getZ(i));
        C.push(g.attributes.aColor.getX(i), g.attributes.aColor.getY(i), g.attributes.aColor.getZ(i)); mat.push(g.attributes.aMat.getX(i));
      }
    }
    const n = P.length / 3, JI = new Float32Array(n * 4), W = new Float32Array(n * 4);
    for (let i = 0; i < n; i++) { JI[i * 4] = BONES.indexOf(bone); W[i * 4] = 1; }
    return { name: `plate_${bone}`, P: Float32Array.from(P), N: Float32Array.from(N), H: Float32Array.from(N), C: Float32Array.from(C), mat: Float32Array.from(mat), uv: null, JI, W, idx: Uint32Array.from({ length: n }, (_, i) => i), image: null };
  });
}

export async function wild({ web, THREE, WEB, BONES, read, solid, bake, write, geoOf }) {
  const { BOSSES } = await web('src/combat/bosses.js');
  const { TUNE } = await web('src/combat/tuning.js');
  const { PAL } = await web('src/vfx/vfx.js');
  const { prop } = await web('src/characters/props.js');
  const TINT = tints(WEB), out = {};
  for (const id of Object.keys(ARENA)) {
    const C = BOSSES[id], sata = id === 'sata', D = await read(sata ? 'shade' : C.fig), body = solid(D), anims = {}, info = {};
    if (sata) { await tint(D.meshes, [.17, .13, .25, .88]); D.meshes.push(...await plates({ web, THREE, WEB, D, BONES })); }
    else if (TINT[id]) await tint(D.meshes, TINT[id]);
    const G = C.prop ? prop(C.prop) : null, style = C.style;
    const spec = { idle: { dur: 2.99 }, walk: { dur: 1 / style.freq, move: [0, 2.4, 4] } };
    for (const name of new Set([...Object.keys(C.attacks), ...KEEP])) { const c = C.clips[name]; if (c?.K) spec[name] = { clip: c, dur: Math.min(c.dur, 8), hits: C.attacks[name]?.hits?.map(h => h.t) || null }; }
    for (const [name, s] of Object.entries(spec)) { anims[name] = bake(D, body, C.stance, style, s, G?.hold); info[name] = +((anims[name].length - 1) / FPS).toFixed(3); }
    await write(D, anims, G ? geoOf(G.geo) : null, id);
    const attacks = { ...C.attacks };
    if (sata) {
      // two of his moves are written as code on the web
      attacks.iai = { ...attacks.iai, blink: attacks.iai.blinks[0] };
      attacks.graves = { ...attacks.graves, plan: [0, 1].map(i => [.8 + i * .35, 'zone', { at: 'foe', r: 1.9, delay: 1.0, dmg: 15, col: 'shade', lead: .45 }]) };
    }
    const { hp, phaseHp } = C.tune;
    out[id] = { name: C.name, title: C.title, arena: ARENA[id], big: false, hp: hp || phaseHp[0], color: PAL[id].a, phases: (C.phases || []).map(p => p[1] || p[0]), clips: info, attacks, then: [], tune: { ...TUNE[LIKE[id]], ...C.tune }, wild: true };
    console.log(id, Object.keys(anims).length);
  }
  const C = BOSSES.wild;
  out.wild = { name: C.name, title: C.title, arena: 'woods', big: false, hp: 0, color: PAL.wild.a, phases: [], clips: {}, attacks: {}, then: Object.keys(ARENA), tune: {}, gauntlet: true, wild: true };
  return out;
}
const FPS = 30;
