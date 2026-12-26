import { execFileSync } from 'node:child_process';
import { copyFile, mkdir, mkdtemp, readFile, readdir, rename, rm, writeFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { basename, dirname, extname, join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { bakeArenas, bakeWildScenery } from './bake_arenas.mjs';
import { bakeDuel } from './bake_duel.mjs';
import { actorData } from './export_actor_data.mjs';
import { bakeStory } from './bake_story.mjs';

const root = resolve(import.meta.dirname, '..');
const source = resolve(process.argv[2] ?? join(root, '../vatBattles'));
const sourceRequire = createRequire(join(source, 'package.json'));
const dep = name => import(pathToFileURL(name === 'three'
  ? join(dirname(sourceRequire.resolve(name)), 'three.module.js') : sourceRequire.resolve(name)));
const web = name => import(pathToFileURL(join(source, name)));
const git = (...args) => execFileSync('git', ['-C', source, ...args], { encoding: 'utf8', maxBuffer: 16 * 1024 * 1024 });

const [{ NodeIO }, { ALL_EXTENSIONS }, { dequantize }, { MeshoptDecoder }, { createCanvas, loadImage }] = await Promise.all([
  dep('@gltf-transform/core'), dep('@gltf-transform/extensions'), dep('@gltf-transform/functions'),
  dep('meshoptimizer'), dep('@napi-rs/canvas'),
]);
await MeshoptDecoder.ready;
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({ 'meshopt.decoder': MeshoptDecoder });
const extensions = new Set(['.glb', '.webp', '.png', '.mp3', '.json', '.bin']);
const directories = ['fighters/', 'campaign/', 'world/', 'sounds/', 'src/ui/art/', 'forge/base/'];
const rootArt = /^(?:icon(?:-\d+)?|v_[\w]+)\.png$/;
const otherData = /^(?:assets\.json|forge\/fighters\/[^/]+\.trace\.json)$/;
const files = git('ls-files', '-z').split('\0').filter(path =>
  rootArt.test(path) || otherData.test(path) || (directories.some(dir => path.startsWith(dir) &&
    (extensions.has(extname(path)) || /(?:LICENSE|CREDITS)/.test(basename(path))))));
const output = join(root, 'assets/generated');
const staging = await mkdtemp(join(root, '.asset-export-'));
const counts = { glb: 0, copied: 0, fonts: 0, data: 0 };

async function copy(from, dest) {
  await mkdir(dirname(dest), { recursive: true });
  await copyFile(from, dest);
}

async function convertModel(from, dest) {
  const doc = await io.read(from);
  await doc.transform(dequantize());
  for (const mesh of doc.getRoot().listMeshes()) {
    for (const primitive of mesh.listPrimitives()) {
      const materialIds = primitive.getAttribute('_MAT');
      if (materialIds?.getType() !== 'SCALAR' || primitive.getAttribute('TEXCOORD_1')) continue;
      const count = materialIds.getCount(), ids = materialIds.getArray();
      const uv2 = new Float32Array(count * 2);
      for (let i = 0; i < count; i++) uv2[i * 2] = ids[i];
      const uvAccessor = values => doc.createAccessor().setType('VEC2').setBuffer(materialIds.getBuffer()).setArray(values);
      if (!primitive.getAttribute('TEXCOORD_0')) primitive.setAttribute('TEXCOORD_0', uvAccessor(new Float32Array(count * 2)));
      primitive.setAttribute('TEXCOORD_1', uvAccessor(uv2));
    }
  }
  for (const texture of doc.getRoot().listTextures()) {
    if (texture.getMimeType() !== 'image/webp') continue;
    const image = await loadImage(Buffer.from(texture.getImage()));
    const canvas = createCanvas(image.width, image.height);
    canvas.getContext('2d').drawImage(image, 0, 0);
    texture.setImage(canvas.toBuffer('image/png')).setMimeType('image/png');
  }
  for (const extension of doc.getRoot().listExtensionsUsed()) {
    if (['EXT_meshopt_compression', 'KHR_mesh_quantization', 'EXT_texture_webp'].includes(extension.extensionName)) extension.dispose();
  }
  const packed = await io.writeBinary(doc);
  const header = Buffer.from(packed.buffer, packed.byteOffset, packed.byteLength);
  const gltf = JSON.parse(header.toString('utf8', 20, 20 + header.readUInt32LE(12)));
  if (gltf.extensionsRequired?.length) throw new Error(`${from}: extensões glTF obrigatórias: ${gltf.extensionsRequired}`);
  await mkdir(dirname(dest), { recursive: true });
  await writeFile(dest, packed);
}

async function writeData(name, value) {
  const dest = join(staging, 'data', name);
  await mkdir(dirname(dest), { recursive: true });
  await writeFile(dest, JSON.stringify(value, null, 2) + '\n');
  counts.data++;
}

function withoutCallbacks(value) {
  if (Array.isArray(value)) return value.filter(v => typeof v !== 'function').map(withoutCallbacks);
  if (value && typeof value === 'object') return Object.fromEntries(Object.entries(value)
    .filter(([, v]) => typeof v !== 'function').map(([k, v]) => [k, withoutCallbacks(v)]));
  return value;
}

async function readTeam(parseAst) {
  // trio.js imports the browser UI; TEAM is a literal independent of it.
  const tree = parseAst(await readFile(join(source, 'src/combat/trio.js'), 'utf8'));
  const team = tree.body.filter(n => n.type === 'ExportNamedDeclaration')
    .flatMap(n => n.declaration?.declarations ?? []).find(n => n.id.name === 'TEAM')?.init;
  if (team?.type !== 'ArrayExpression' || !team.elements.every(n => n?.type === 'Literal' && typeof n.value === 'string')) {
    throw new Error('src/combat/trio.js: esperado um array literal de IDs em TEAM');
  }
  return team.elements.map(n => n.value);
}

async function readSceneData(SCENES, team) {
  const { Scene, Vector3 } = await dep('three');
  class Partner {
    constructor(_game, id) {
      Object.assign(this, { id, pos: new Vector3(), clips: {}, an: { play() {} } });
    }
  }
  return Object.fromEntries(Object.entries(SCENES).map(([id, build]) => {
    const scene = new Scene(), boss = { pos: new Vector3(0, 0, 2), C: {} };
    const game = { scene, boss, figs: {}, fx: {} };
    const player = Object.assign(new Partner(game, team[0]), { pal: {}, kit: { ult: id }, orb: {} });
    const { actors, ...data } = build(null, game, player, boss, new Vector3(0, 0, 1), Partner);
    scene.traverse(node => { node.geometry?.dispose(); node.material?.dispose(); });
    return [id, withoutCallbacks(actors ? { ...data, actors: actors.map(a => a.id) } : data)];
  }));
}

async function readRoster({ MOVES, ATTRS, attrOf }, { RULES, SHAPE, artsOf }) {
  const [{ TRAITS, STATS }, { FORMS, ILL, SKILLS }, { SIGNATURE }, { SCENES }, { GEAR, ITEMS }, { parseAst }] = await Promise.all([
    web('src/combat/weapons.js'), web('src/combat/skillset.js'), web('src/combat/signature.js'),
    web('src/combat/ultimates.js'), web('src/combat/gear.js'), dep('vite'),
  ]);
  const { heroes, guests = [] } = JSON.parse(await readFile(join(source, 'fighters/roster.json'), 'utf8'));
  const fighters = {}, arts = {}, skillIds = {};
  const skills = { ...Object.fromEntries(Object.entries(ITEMS).filter(([, item]) => item.kind === 'skills')), ...SKILLS };
  for (const id of [...heroes, ...guests]) {
    const o = JSON.parse(await readFile(join(source, 'fighters', id, 'fighter.json'), 'utf8'));
    if (!MOVES[o.moves]) throw new Error(`${id}: movimentos desconhecidos "${o.moves}"`);
    fighters[id] = { ...o, tune: o.tune ?? {}, points: o.attr, attr: attrOf(o.attr), guest: guests.includes(id) ? 1 : 0 };
    arts[id] = Object.fromEntries(Object.keys(MOVES).map(moves => [moves, artsOf(id, moves)]));
    skillIds[id] = [...new Set([...GEAR[id].items.filter(k => ITEMS[k]?.kind === 'skills'), ...(FORMS[o.form]?.slots ?? [])])];
  }
  const team = await readTeam(parseAst);
  return withoutCallbacks({ heroes, guests, fighters, team, rules: RULES, shape: SHAPE, arts, attrs: ATTRS,
    traits: TRAITS, stats: STATS, forms: FORMS, ill: ILL, skills, skill_ids: skillIds, signature: SIGNATURE,
    scenes: await readSceneData(SCENES, team) });
}

async function campaignEncounters(chapters, themes) {
  const { createServer } = await dep('vite');
  const server = await createServer({
    root: source, configFile: false, server: { middlewareMode: true, ws: false },
    optimizeDeps: { noDiscovery: true, include: [] },
  });
  try {
    const { BOSSES } = await server.ssrLoadModule('/src/combat/bosses.js');
    const { ROUTES } = await server.ssrLoadModule('/src/combat/hunts/index.js');
    return Object.fromEntries(chapters.map(chapter => {
      if (chapter.abre) return [chapter.id, { kind: chapter.abre, arena: 'wild', theme: 'wild' }];
      if (!chapter.foe) return [chapter.id, { kind: 'announced' }];
      const entry = chapter.from?.hunt ? ROUTES[chapter.from.hunt] : chapter.from;
      const boss = entry?.boss ?? chapter.foe;
      return [chapter.id, {
        kind: 'fight', boss, arena: entry?.arena ?? BOSSES[boss].arena,
        theme: Object.hasOwn(themes, boss) ? boss : null,
      }];
    }));
  } finally {
    await server.close();
  }
}

try {
  for (const path of files) {
    const from = join(source, path), dest = join(staging, path);
    if (path.endsWith('.glb')) {
      await convertModel(from, dest);
      counts.glb++;
    } else {
      await copy(from, dest);
      counts.copied++;
    }
  }
  const { dependencies } = JSON.parse(await readFile(join(source, 'package.json'), 'utf8'));
  for (const name of Object.keys(dependencies).filter(name => name.startsWith('@fontsource/'))) {
    const family = basename(name);
    const from = join(source, 'node_modules', name), dest = join(staging, 'fonts', family);
    await copy(join(from, 'LICENSE'), join(dest, 'LICENSE.txt'));
    for (const file of (await readdir(join(from, 'files'))).sort()) {
      if (!file.endsWith('.woff2')) continue;
      await copy(join(from, 'files', file), join(dest, file));
      counts.fonts++;
    }
  }
  const [tuning, { ATOS, CAPITULOS }, { CENAS }, { ATTACKS }, arts,
    { ARENAS }, { MOODS, moodOf }, { THEMES }] = await Promise.all([
    web('src/combat/tuning.js'), web('src/story/chapters.js'), web('src/story/scenes.js'), web('src/combat/attacks.js'), web('src/combat/arts.js'),
    web('src/world/arenas.js'), web('src/world/moods.js'), web('src/audio/score.js'),
  ]);
  const { TUNE, DIFF, MOVES, attrOf } = tuning, { RULES } = arts;
  const shinkai = JSON.parse(await readFile(join(source, 'fighters/shinkai/fighter.json'), 'utf8'));
  await writeData('tuning.json', { tune: TUNE, diff: DIFF, moves: MOVES, rules: RULES, shinkai: attrOf(shinkai.attr) });
  const roster = await readRoster(tuning, arts);
  await writeData('roster.json', roster);
  await writeData('actors.json', await actorData(web, MOVES, [...roster.heroes, ...roster.guests]));
  const encounters = await campaignEncounters(CAPITULOS, THEMES);
  await writeData('chapters.json', { acts: ATOS, chapters: CAPITULOS, encounters });
  const moodIds = new Map(Object.entries(MOODS).map(([id, value]) => [value, id]));
  await writeData('scenes.json', CENAS);
  await writeData('story.json', await bakeStory({ dep, io, staging, source, chapters: CAPITULOS, scenes: CENAS }));
  await writeData('cronos.json', ATTACKS);
  await writeData('duel.json', await bakeDuel({ dep, web, io, staging }));
  await bakeWildScenery({ dep, web, io, staging });
  const bakedArenas = await bakeArenas({ dep, web, io, staging, files });
  const geometry = new Map(bakedArenas.map(arena => [arena.id, arena]));
  await writeData('arenas.json', {
    arenas: Object.entries(ARENAS).map(([id, [, name, passage]]) => ({
      id, name, passage: Boolean(passage), mood: moodIds.get(moodOf(id)), ...geometry.get(id),
    })),
    moods: MOODS,
  });
  counts.data += 2;
  await writeData('source.json', { schema: 1, commit: git('rev-parse', 'HEAD').trim(),
    counts: { ...counts, data: counts.data + 1 }, assets: files });
  await mkdir(dirname(output), { recursive: true });
  await rm(output, { recursive: true, force: true });
  await rename(staging, output);
  console.log(`vatBattles: ${counts.glb} GLB, ${counts.copied} outros arquivos, ${counts.fonts} fontes, ${counts.data} JSON gerados.`);
} finally {
  await rm(staging, { recursive: true, force: true });
}
