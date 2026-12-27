import { execFileSync } from 'node:child_process';
import { readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { runInNewContext } from 'node:vm';

const source = resolve(process.argv[2] || '../vatBattles');
const src = file => pathToFileURL(resolve(source, file));
const wild = file => import(src('src/world/wild/' + file + '.js'));
const read = file => readFileSync(src('src/' + file), 'utf8');
const commit = execFileSync('git', ['-C', source, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim();
const THREE = await import(src('node_modules/three/build/three.module.js'));
const [
  sites, dungeons, rooms, great, globe, land, regions, academy, forge, giza, sea, works,
  story, wayside, sights, walled, deep, infinity, nature, sky, parts, horse, passage, flora, south, vistas, combat,
] = await Promise.all([
  ...['sites', 'dungeons', 'rooms', 'great', 'globe', 'land', 'regions', 'academy', 'forgemount', 'giza',
    'seacity', 'works', 'story', 'wayside', 'sights', 'walled', 'deep', 'infinity', 'nature', 'sky', 'parts',
    'horse', 'passage', 'flora', 'south', 'vistas'].map(wild),
  import(src('src/combat/wild/data.js')),
]);
const pick = (obj, ids) => Object.fromEntries(ids.split(' ').map(id => [id, obj[id]]));
const json = value => JSON.stringify(value, (_key, v) => typeof v === 'function' ? undefined : v);
const write = (file, data) => {
  const lines = Object.entries(data).map(([id, value]) => {
    const body = Array.isArray(value) ? '[\n' + value.map(v => '\t' + json(v) + ',').join('\n') + '\n]'
      : value && typeof value === 'object' ? '{\n' + Object.entries(value)
        .map(([k, v]) => '\t' + json(k) + ': ' + json(v) + ',').join('\n') + '\n}' : json(value);
    return 'const ' + id + ' = ' + body;
  });
  writeFileSync(new URL('../scripts/world/' + file + '_data.gd', import.meta.url),
    'extends RefCounted\n\n# Dados de vatBattles ' + commit + ': tools/extract_world_places.mjs.\n' + lines.join('\n') + '\n');
};
const evaluate = (file, start, end, expr, imports = {}) => {
  const code = read(file);
  const a = code.indexOf(start), b = code.indexOf(end, a);
  if (a < 0 || b < 0) throw new Error('Trecho não encontrado: ' + file);
  return runInNewContext(code.slice(a, b).replace(/^export /gm, '') + '\n;(' + expr + ')', imports, { filename: file });
};
const wildData = (file, ...args) => evaluate('world/wild/' + file + '.js', ...args);
const material = new THREE.MeshBasicMaterial();
const collect = build => {
  const solids = [];
  const result = build({ solid: (_id, solid) => (solids.push(solid), solid) });
  result?.group?.traverse(node => {
    if (node.geometry) node.geometry.dispose();
  });
  return { result, solids };
};
const collectSite = build => {
  const { result, solids } = collect(build);
  for (const geometry of result?.g ?? []) geometry.dispose();
  return { result, solids };
};

const coverage = [
  ...Object.values(regions.SPOTS.camps).map(c => c.at),
  ...'forge hatch fire barn lift cage plaza shut fountain shop door stone cut wall gate'.split(' ').map(k => regions.SPOTS[k]),
  ...['graves', 'works', 'frost'].flatMap(k => regions.SPOTS[k]),
].filter(Boolean).map(v => [v.x, v.z]);
coverage.push(...combat.LOOT.filter(l => l[1] === 'land').map(l => [l[2].x, l[2].z]));
write('sites', { ...pick(sites, 'SITES ROOM'), COVERAGE_POINTS: coverage });

const dungeonSolids = {}, dungeonFires = {};
for (const id of Object.keys(dungeons.DUNGEONS)) {
  const { result, solids } = collect(track => dungeons.dungeon(id, material, track));
  dungeonSolids[id] = solids;
  dungeonFires[id] = result.fires;
}
const entrance = Object.fromEntries(dungeons.ENTRIES.map(e => [e[1], e]));
write('dungeons', { ...pick(dungeons, 'DUNGEONS ENTRIES POOL'), SOLIDS: dungeonSolids, FIRES: dungeonFires,
  LAND_ENTRANCES: {
    d_bunker: [regions.SPOTS.cut.x, regions.SPOTS.cut.z],
    d_cata: entrance.e_tomb.slice(2),
    d_well: [land.PLACE.farm.x + 9, land.PLACE.farm.z - 1.4],
    d_engine: [regions.SPOTS.lift.x, regions.SPOTS.lift.z],
    d_ice: entrance.e_ice.slice(2),
  },
});
write('rooms', pick(rooms, 'ROOMS'));

// Executa o built() original sem iniciar a UI nem carregar CSS.
const tacmap = read('ui/tacmap/tacmap.js');
const scene = new THREE.Group();
const built = runInNewContext('(function ' + tacmap.slice(tacmap.indexOf('  built() {'),
  tacmap.indexOf('  /** the name of the sea')).trim() + ')', {
  THREE, PLACES: globe.PLACES, WATER: land.WATER,
  heightAt: (x, z) => Math.max(land.WATER, globe.outside(x, z) ? land.beyondEdge(x, z) : land.ground(x, z)) - land.WATER,
});
built.call({ scene });
const volumes = scene.children[0].children.map(m => {
  const p = m.geometry.parameters;
  const pyr = !p;
  const deck = pyr ? globe.PLACES.flatMap(p => (p.great?.decks ?? []).filter(d => d.k === 'pyr')
    .map(d => ({ ...d, x: p.x + d.x, z: p.z + d.z }))).find(d => d.x === m.position.x && d.z === m.position.z) : null;
  const data = { kind: pyr ? 'pyr' : 'box', x: m.position.x, y: m.position.y, z: m.position.z,
    yaw: m.rotation.y, w: pyr ? deck.b * 2 : p.width, h: pyr ? deck.H : p.height, d: pyr ? deck.b * 2 : p.depth,
    colors: m.material.map(mat => '#' + mat.color.getHexString()) };
  m.geometry.dispose();
  return data;
});
const greatSolids = {}, greatFires = {};
for (const [id, build] of Object.entries({ 'M-04': academy.academy, 'M-05': academy.thicket, 'M-17': forge.forgemount, 'T-07': giza.giza })) {
  const { solids } = collect(track => {
    const first = regions.fires.length;
    const W = new works.Work(globe.PLACES.find(p => p.cod === id), track, true);
    for (const _step of build(W)) { /* os geradores constroem por partes */ }
    greatFires[id] = regions.fires.slice(first);
    for (const g of [...W.main, ...W.fine]) g.dispose();
  });
  greatSolids[id] = solids;
}
const domino = collect(track => sea.domino(material, track, () => false));
const seaLayout = wildData('seacity', 'const LONG', 'const mid', '{LONG, HALF, TUBE, DOME, TOP, DEEP, PLAZA, RINGS}');
const deepSolids = Object.fromEntries(Object.keys(deep.DEEP).map(id => [id, collect(track => deep.deep(id, material, track)).solids]));
const coastDoor = globe.placeOf('N-27');
write('great', {
  ...pick(great, 'GREAT YARD CRATER SAND PYRAMIDS POND SPHINX'), BUILT: volumes, SOLIDS: greatSolids, FIRES: greatFires,
  FORGE_GATE: forge.GATE, FORGE_ANVIL: wildData('forgemount', 'export const GATE', 'export function chain', 'ANVIL'),
  GIZA_DOOR: giza.DOOR, DOMINO: sea.DOMINO, DOMINO_LAYOUT: seaLayout, DOMINO_SOLIDS: domino.solids,
  DOMINO_DOOR: [coastDoor.x, coastDoor.z - 9.4],
  INFINITY_DOOR: [regions.SPOTS.stone.x, regions.SPOTS.stone.z],
  DOMINO_HEIGHTS: Array.from({ length: seaLayout.LONG + 1 }, (_, i) => domino.result.height(0, -i)),
  DEEP: deep.DEEP, DEEP_SOLIDS: deepSolids, INFINITY: infinity.INFINITY,
  INFINITY_LAYOUT: wildData('infinity', 'const ROOM', 'export const INFINITY', '{ROOM, WAY, HALFW}'),
});

const siteSolids = {};
const oldPlaces = { ...pick(regions, 'start farm castle snow tomb ring'), ...pick(south, 'sorcerer oak stone hunters wilds'),
  city: walled.town, passage: passage.passage };
let float;
for (const [id, build] of Object.entries(oldPlaces)) {
  const { result, solids } = collectSite(build);
  siteSolids[id] = solids;
  if (id === 'ring') float = result.float;
}
for (const id of Object.keys(regions.SPOTS.camps).filter(id => id !== 'start')) {
  siteSolids['camp:' + id] = collectSite(track => regions.camp(track, id)).solids;
}
siteSolids.vistas = collect(track => {
  for (const mesh of vistas.vistas(track, material)) mesh.geometry.dispose();
}).solids;
for (const p of globe.MARKS) {
  if (!p.sight || !sights.SIGHT[p.cod]) continue;
  siteSolids[p.cod] = collectSite(track => {
    const site = new parts.Site(track, p);
    sights.sight(site, p);
    return site;
  }).solids;
}
for (const B of globe.BRIDGES) {
  const key = 'bridge:' + B.x + ',' + B.z;
  siteSolids[key] = collectSite(track => {
    const site = new parts.Site(track, B);
    sights.bridge(site, B);
    return site;
  }).solids;
}
const scenery = {
  ...pick(story, 'AFTER STORY SIGHTS CHAIN SPINES RIVERS BUNKER'),
  ...pick(parts, 'DK IRON STONE PALE WOOD EMBER SNOW'), ...pick(nature, 'TREES GIRTH'),
  THINGS: Object.fromEntries(Object.entries(nature.THINGS).map(([id, spec]) => [id, spec.slice(1)])),
  REMADE: Object.keys(nature.REMADE), FINDS: Object.keys(nature.FINDS),
  ...pick(sky, 'MOOD INFINITE HOLLOW PRAIRIE TUNNEL AIR'),
  DAYS: wildData('sky', 'const K', 'const mix3', 'DAYS', { THREE }),
  ...pick(horse, 'COATS'), ...wildData('horse', 'const LEGS', 'export class Horse', '{LEGS, BEAT}'),
  MARK: sights.MARK, INNS: wayside.waymarks(), SIGNS: wayside.signs(), CITY_LOCKED: walled.CITY_LOCKED, SOLIDS: siteSolids,
  FLOATING_BLOCKS: float,
};
const field = new THREE.Group();
const treeSolids = [];
const woods = new flora.Woods(field, { solid: (_id, solid) => treeSolids.push(solid) }, material);
scenery.WOODS = woods.T.map(({ x, z, h, k, s, v, r }, i) => [x, z, h, k, s, v, r, treeSolids[i].r]);
const rocks = collect(track => flora.boulders(field, track, material));
scenery.BOULDERS = rocks.result.flatMap(({ list }, type) => list.map(m => {
  const at = new THREE.Vector3(), q = new THREE.Quaternion(), scale = new THREE.Vector3();
  m.decompose(at, q, scale);
  return [at.x, at.y, at.z, q.x, q.y, q.z, q.w, scale.x, scale.y, scale.z, type];
}));
scenery.BOULDER_SOLIDS = rocks.solids;
field.traverse(node => node.geometry?.dispose());
write('structures', scenery);

const counts = {
  sites: sites.SITES.length, crows: sites.SITES.filter(s => s[0] === 'crow').length,
  dungeons: Object.fromEntries(Object.entries(dungeons.DUNGEONS).map(([id, D]) =>
    [id, [D.rooms.length, D.doors.length, D.sites.filter(s => s[0] !== 'prize').length,
      D.foes.flatMap(f => f[2]).length, dungeonSolids[id].length]])),
  rooms: Object.keys(rooms.ROOMS).length, built: volumes.length,
};
writeFileSync(new URL('../tests/world_places_cases.json', import.meta.url), json(counts) + '\n');
console.log(json(counts));
