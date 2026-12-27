import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';

export async function bakeStory({ dep, io, staging, source, chapters, scenes }) {
  const [{ createServer }, three, { Document }, { createCanvas, Path2D }] = await Promise.all([
    dep('vite'), dep('three'), dep('@gltf-transform/core'), dep('@napi-rs/canvas'),
  ]);
  const server = await createServer({
    root: source, configFile: false, optimizeDeps: { noDiscovery: true, include: [] },
    server: { middlewareMode: true, ws: false, watch: null },
  });
  try {
    const { BOSSES } = await server.ssrLoadModule('/src/combat/bosses.js');
    const roster = await server.ssrLoadModule('/src/characters/roster.js');
    const { ARENAS } = await server.ssrLoadModule('/src/world/arenas.js');
    const { ROUTES } = await server.ssrLoadModule('/src/combat/hunts/index.js');
    const { moodOf } = await server.ssrLoadModule('/src/world/moods.js');
    const { LOCAIS } = await server.ssrLoadModule('/src/story/atlas.js');
    const { Rig, BONES } = await server.ssrLoadModule('/src/characters/rig.js');
    const { NEUTRAL, Animator } = await server.ssrLoadModule('/src/anim/pose.js');
    const { EASE } = await server.ssrLoadModule('/src/core/math.js');
    const easing = new Map(Object.entries(EASE).map(([key, value]) => [value, key]));
    const { CALM } = await server.ssrLoadModule('/src/ui/palco.js');
    const R = await roster.loadRoster();
    const heroes = [...R.heroes, ...R.guests];
    const sheets = importSheets(staging);
    const cast = new Set(Object.values(scenes).flatMap(s => Object.values(s).flatMap(lines =>
      lines.flatMap(l => [l.quem, ...(l.com || '').split(/[ |]+/)].filter(Boolean)))));
    heroes.forEach(id => cast.add(id));
    const rivals = Object.fromEntries(chapters.filter(c => c.foe).map(c =>
      [c.id, c.from?.hunt ? ROUTES[c.from.hunt].boss : c.from?.boss || c.foe]));
    const actors = {}, arenas = {}, locations = {};
    for (const [id, rival] of Object.entries(rivals)) {
      const b = BOSSES[rival];
      if (!b) throw new Error(`Adversário da história não encontrado: ${id}/${rival}`);
      actors[rival] = { name: b.name, arena: b.arena, art: roster.art(rival), color: b.vs };
    }
    for (const id of cast) {
      const b = BOSSES[id], body = roster.body(id), sheet = await sheets(body);
      if (!b && !sheet) continue;
      actors[id] = { ...actors[id], name: b?.name || (await sheets(id))?.name || id,
        body, hero: heroes.includes(id), big: Math.max(1, b?.big || 1), procedural: !!b?.figure };
    }
    for (const l of LOCAIS) locations[l.cod] = l.nome;
    const wanted = new Set(chapters.filter(c => scenes[c.id]).map(c => c.abre ? 'wild' : actors[rivals[c.id]]?.arena || 'courtyard'));
    for (const s of Object.values(scenes)) for (const lines of Object.values(s)) for (const l of lines)
      if (l.onde) wanted.add(l.onde);
    const dest = join(staging, 'story');
    await mkdir(join(dest, 'actors'), { recursive: true });
    await mkdir(join(dest, 'arenas'), { recursive: true });
    const baked = new Map();
    for (const id of cast) {
      const a = actors[id];
      if (!a?.body) continue;
      const key = a.procedural || BOSSES[id]?.big > 1.4 ? id : a.body;
      if (!baked.has(key)) {
        const args = { id, key, a, staging, dest, io, three, Rig, BONES, NEUTRAL, CALM, Animator,
          boss: BOSSES[id], source, Document };
        baked.set(key, await (['beast', 'cell', 'rhadamanthus'].includes(id) ? proceduralPose(args) : actorPose(args)));
      }
      Object.assign(a, baked.get(key));
    }
    for (const id of wanted) {
      const key = ARENAS[id] ? id : 'courtyard';
      if (!arenas[key]) {
        const [Stage, name] = ARENAS[key];
        arenas[key] = { name, mood: moodOf(key) };
        if (key !== 'wild') {
          const scene = new three.Scene();
          globalThis.document = { createElement: () => createCanvas(1, 1) };
          globalThis.Path2D = Path2D;
          try {
            new Stage(scene);
          } finally {
            delete globalThis.document;
            delete globalThis.Path2D;
          }
          if (await sceneGeometry({ key, scene, path: join(dest, 'arenas'), three, Document, io })) arenas[key].mesh = key;
        }
      }
      if (key !== id) arenas[id] = arenas[key];
    }
    const combat = Object.fromEntries(Object.entries(BOSSES).map(([id, boss]) => [id, {
      body: roster.body(id), stance: boss.stance, style: boss.style, clips: boss.clips,
    }]));
    const serializeMotion = (_, value) => {
      if (value && typeof value.f === 'function') {
        const { f, ...key } = value;
        return { ...key, ease: easing.get(f) };
      }
      return value;
    };
    const motionDir = join(staging, 'data', 'boss_motion');
    await mkdir(motionDir, { recursive: true });
    for (const [id, entry] of Object.entries(combat))
      await writeFile(join(motionDir, id + '.json'), JSON.stringify(entry, serializeMotion));
    const models = {};
    for (const body of new Set([...heroes.map(roster.body), ...Object.values(combat).map(c => c.body)])) {
      try {
        const doc = await io.read(join(staging, 'fighters', body, 'model.glb'));
        const { scale = 1, lift = 0, weapon } = doc.getRoot().listScenes()[0].getExtras();
        models[body] = { scale, lift, weapon };
      } catch (error) {
        if (error.code !== 'ENOENT') throw error;
      }
    }
    await writeFile(join(motionDir, 'models.json'), JSON.stringify(models));
    return { actors, arenas, heroes, rivals, locations,
      routes: Object.fromEntries(Object.entries(ROUTES).map(([k, { boss, arena }]) => [k, { boss, arena }])) };
  } finally {
    await server.close();
  }
}

function importSheets(staging) {
  const cache = new Map();
  return id => {
    if (!cache.has(id)) cache.set(id, readFile(join(staging, 'fighters', id, 'fighter.json'), 'utf8')
      .then(JSON.parse).catch(e => { if (e.code === 'ENOENT') return null; throw e; }));
    return cache.get(id);
  };
}

async function actorPose({ id, key, a, staging, dest, io, three, Rig, BONES, NEUTRAL, CALM, Animator, boss }) {
  let doc;
  const body = id === 'kenjiropb' ? 'kenjiro' : a.body;
  try { doc = await io.read(join(staging, 'fighters', body, 'model.glb')); }
  catch (e) { if (e.code === 'ENOENT') return {}; throw e; }
  const { Matrix4, Vector3, Quaternion } = three;
  const root = doc.getRoot(), buffer = root.listBuffers()[0], scene = root.listScenes()[0];
  const extra = scene.getExtras(), nodes = new Map(root.listNodes().map(n => [n.getName(), n]));
  if (!BONES.every(n => nodes.has(n))) return { scale: extra.scale ?? 1 };
  if (id === 'kenjiropb') for (const mesh of root.listMeshes()) for (const p of mesh.listPrimitives()) {
    const color = p.getAttribute('COLOR_0');
    if (!color) continue;
    for (let i = 0, rgba = []; i < color.getCount(); i++) {
      color.getElement(i, rgba);
      const l = .30 * rgba[0] + .56 * rgba[1] + .14 * rgba[2], k = Math.max(0, Math.min(1, l / .85));
      color.setElement(i, [1, 1, 1].map(() => l * .45 + k * k * (3 - 2 * k) * .55).concat(rgba.slice(3)));
    }
  }
  const rig = new Rig(Object.fromEntries(BONES.map(n => [n, new Vector3(...nodes.get(n).getWorldTranslation())])),
    1, extra.lift || 0);
  const plain = { h: [0, .93, 0], hr: [0, 0, 0], s: [1, 0, 0], hd: [0, 0, 0],
    RF: [-.12, 0, 0, -10, 0], LF: [.13, 0, .02, 11, 0] };
  const C = CALM[id] || plain, creature = boss?.big > 1.4 && boss.stance;
  const animator = creature ? new Animator(boss.stance, boss.style || {}) : null;
  const t = new Float32Array(61), input = doc.createAccessor().setType('SCALAR').setBuffer(buffer).setArray(t);
  const animation = doc.createAnimation('cena');
  const index = new Map(BONES.map((name, i) => [name, i]));
  const tracks = [...BONES, ...(nodes.has('weapon') ? ['weapon'] : [])].map((name, i) =>
    ({ name, i, p: [], q: [], parent: index.get(nodes.get(name).getParentNode()?.getName()) }));
  const m = new Matrix4(), p = new Vector3(), q = new Quaternion(), s = new Vector3();
  for (let frame = 0; frame < t.length; frame++) {
    const time = t[frame] = frame * (2 * Math.PI / 1.5) / (t.length - 1);
    const br = Math.sin(time * 1.5);
    rig.solve(animator ? animator.update(1 / 60) : { ...NEUTRAL, ...C, two: 0, hang: 1,
      h: [C.h[0], C.h[1] - br * .003, C.h[2]], s: [C.s[0] + br * 1.3, C.s[1], C.s[2]] });
    for (const { name, i, parent, p: positions, q: rotations } of tracks) {
      if (name === 'weapon') m.copy(rig.weapon.m);
      else if (parent !== undefined) m.copy(rig.mats[parent]).invert().multiply(rig.mats[i]);
      else m.multiplyMatrices(rig.root, rig.mats[i]);
      m.decompose(p, q, s);
      positions.push(...p.toArray());
      rotations.push(...q.toArray());
    }
  }
  for (const track of tracks) for (const [path, values] of [['translation', track.p], ['rotation', track.q]]) {
    const output = doc.createAccessor().setType(path === 'translation' ? 'VEC3' : 'VEC4')
      .setBuffer(buffer).setArray(Float32Array.from(values));
    const sampler = doc.createAnimationSampler().setInput(input).setOutput(output);
    animation.addSampler(sampler).addChannel(doc.createAnimationChannel()
      .setTargetNode(nodes.get(track.name)).setTargetPath(path).setSampler(sampler));
  }
  await io.write(join(dest, 'actors', key + '.glb'), doc);
  return { mesh: key, scale: extra.scale ?? 1, height: Math.max(1.2,
    (nodes.get('head').getWorldTranslation()[1] + .22) * (extra.scale ?? 1)) };
}

async function proceduralPose({ id, key, a, dest, io, three, boss, source, Document }) {
  const { Request, fetch } = globalThis;
  const host = 'https://vatbattles.invalid/';
  globalThis.Request = class extends Request {
    constructor(url, init) { super(typeof url === 'string' ? new URL(url, host) : url, init); }
  };
  globalThis.fetch = request => {
    const url = typeof request === 'string' ? request : request.url;
    if (url === host + 'fighters/beast/model.glb')
      return readFile(join(source, 'fighters/beast/model.glb')).then(bytes => ({
        status: 200, headers: new Headers(), arrayBuffer: () => new Uint8Array(bytes).buffer,
      }));
    throw new Error(`Recurso não previsto no bake do elenco: ${url}`);
  };
  let fig;
  try {
    fig = await boss.figure();
  } finally {
    globalThis.Request = Request;
    globalThis.fetch = fetch;
  }
  if (id === 'rhadamanthus') {
    fig.hands.forEach(hand => { hand.q.z -= fig.pos.z; });
    fig.pos.z = 0;
  } else if (id === 'beast') {
    fig.hands.forEach(hand => { hand.q.z -= fig.pos.z; });
    fig.head.q.z -= fig.pos.z;
    fig.pos.z = 0;
  }
  fig.update(1 / 60);
  const height = Math.min(12, Math.max(1.2, fig.rig.world('head').y + .22 * a.big));
  const scene = new three.Scene();
  fig.group.updateMatrixWorld(true);
  fig.group.traverse(mesh => {
    if (!mesh.isMesh || !mesh.geometry?.attributes.aColor ||
        mesh === fig.hull || mesh.material.side === three.BackSide) return;
    let geometry = mesh.geometry;
    if (mesh.isSkinnedMesh) {
      geometry = geometry.clone();
      const positions = geometry.attributes.position, p = new three.Vector3();
      for (let i = 0; i < positions.count; i++) {
        mesh.applyBoneTransform(i, p.fromBufferAttribute(positions, i));
        positions.setXYZ(i, p.x, p.y, p.z);
      }
      geometry.deleteAttribute('normal');
      geometry.computeVertexNormals();
    }
    const node = new three.Mesh(geometry, mesh.material);
    node.matrixAutoUpdate = false;
    node.matrix.copy(mesh.matrixWorld);
    scene.add(node);
  });
  await sceneGeometry({ key, scene, path: join(dest, 'actors'), three, Document, io });
  return { mesh: key, scale: 1, height };
}

async function sceneGeometry({ key, scene, path, three, Document, io }) {
  const doc = new Document(), buffer = doc.createBuffer(), stage = doc.createScene(key);
  doc.getRoot().setDefaultScene(stage);
  const material = doc.createMaterial('cenário').setRoughnessFactor(.94);
  const meshes = new Map(), matrix = new three.Matrix4(), p = new three.Vector3();
  const q = new three.Quaternion(), s = new three.Vector3();
  scene.updateMatrixWorld(true);
  scene.traverseVisible(mesh => {
    const g = mesh.geometry;
    if (!mesh.isMesh || !g?.attributes.aColor || mesh.material.side === three.BackSide ||
        mesh.material.transparent || g.isInstancedBufferGeometry) return;
    if (!meshes.has(g)) {
      const primitive = doc.createPrimitive().setMaterial(material);
      if (!g.getAttribute('normal')) g.computeVertexNormals();
      for (const [from, to] of [['position', 'POSITION'], ['normal', 'NORMAL'], ['aColor', 'COLOR_0']]) {
        const attr = g.getAttribute(from);
        primitive.setAttribute(to, doc.createAccessor().setBuffer(buffer)
          .setType(attr.itemSize === 4 ? 'VEC4' : 'VEC3').setArray(attr.array));
      }
      if (g.index) primitive.setIndices(doc.createAccessor().setBuffer(buffer).setType('SCALAR').setArray(g.index.array));
      meshes.set(g, doc.createMesh().addPrimitive(primitive));
    }
    for (let i = 0; i < (mesh.isInstancedMesh ? mesh.count : 1); i++) {
      if (mesh.isInstancedMesh) { mesh.getMatrixAt(i, matrix); matrix.premultiply(mesh.matrixWorld); }
      else matrix.copy(mesh.matrixWorld);
      matrix.decompose(p, q, s);
      stage.addChild(doc.createNode().setMesh(meshes.get(g)).setTranslation(p.toArray())
        .setRotation(q.toArray()).setScale(s.toArray()));
    }
  });
  if (!stage.listChildren().length) return false;
  await io.write(join(path, key + '.glb'), doc);
  return true;
}
