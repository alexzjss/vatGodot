import { execFileSync } from 'node:child_process';
import { copyFile, mkdir, mkdtemp, readFile, readdir, rename, rm, writeFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { basename, dirname, extname, join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { bakeDuel } from './bake_duel.mjs';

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
  const [{ TUNE, DIFF, MOVES, attrOf }, { ATOS, CAPITULOS }, { CENAS }, { ATTACKS }, { RULES },
    { ARENAS }, { MOODS, moodOf }, { THEMES }] = await Promise.all([
    web('src/combat/tuning.js'), web('src/story/chapters.js'), web('src/story/scenes.js'), web('src/combat/attacks.js'), web('src/combat/arts.js'),
    web('src/world/arenas.js'), web('src/world/moods.js'), web('src/audio/score.js'),
  ]);
  const shinkai = JSON.parse(await readFile(join(source, 'fighters/shinkai/fighter.json'), 'utf8'));
  await writeData('tuning.json', { tune: TUNE, diff: DIFF, moves: MOVES, rules: RULES, shinkai: attrOf(shinkai.attr) });
  const encounters = await campaignEncounters(CAPITULOS, THEMES);
  await writeData('chapters.json', { acts: ATOS, chapters: CAPITULOS, encounters });
  const moodIds = new Map(Object.entries(MOODS).map(([id, value]) => [value, id]));
  await writeData('arenas.json', {
    arenas: Object.entries(ARENAS).map(([id, [, name, passage]]) => ({
      id, name, passage: Boolean(passage), mood: moodIds.get(moodOf(id)),
    })),
    moods: MOODS,
  });
  await writeData('scenes.json', CENAS);
  await writeData('cronos.json', ATTACKS);
  await writeData('duel.json', await bakeDuel({ dep, web, io, staging }));
  await writeData('source.json', { schema: 1, commit: git('rev-parse', 'HEAD').trim(),
    counts: { ...counts, data: counts.data + 1 }, assets: files });
  await mkdir(dirname(output), { recursive: true });
  await rm(output, { recursive: true, force: true });
  await rename(staging, output);
  console.log(`vatBattles: ${counts.glb} GLB, ${counts.copied} outros arquivos, ${counts.fonts} fontes, ${counts.data} JSON gerados.`);
} finally {
  await rm(staging, { recursive: true, force: true });
}
