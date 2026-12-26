import { readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { runInNewContext } from 'node:vm';

const source = resolve(process.argv[2] || '../vatBattles', 'src');
const target = new URL('../scripts/world/', import.meta.url);
const read = file => readFileSync(resolve(source, file + '.js'), 'utf8');
const slice = (s, from, to) => s.slice(s.indexOf(from), to ? s.indexOf(to) : undefined);
const load = (file, exports, imports = {}, select = s => s) => {
  const body = select(read(file)).replace(/\bexport\s*\{[^}]*\}\s*(?:from\s*'[^']*')?\s*;/g, '').replace(/\bexport\s+(?=const|function|class)/g, '');
  return runInNewContext(body + '\n;({' + exports + '})', imports, { filename: file + '.js' });
};
const world = (file, ...args) => load('world/wild/' + file, ...args);
const math = load('core/math', 'clamp, lerp, smooth, rng, TAU', {}, s => slice(s, 'export const TAU', 'export const rand'));
math.V = (x = 0, y = 0, z = 0) => ({ x, y, z });
const noise = world('noise', 'vn, fbm, ridge', math, s => s.split('\n').slice(1).join('\n'));
const story = world('story', 'STORY, SIGHTS, SPINES, RIVERS, CHAIN', math, s => s.replace(/^import .*?; /m, ''));
const great = world('great', 'GREAT, deckAt, roofAt, PYRAMIDS, POND, FM', { ...math, ...noise }, s => slice(s, 'const { hypot'));
const lands = world('lands', 'TERRAS, AIRS, landAt, rise, chill, river, blend', { ...math, ...noise, ...story }, s => slice(s, 'const { abs'));
const atlas = load('story/atlas', 'NACOES, LOCAIS, ROTAS');
const geography = load('story/geography', 'LANDS');
const globe = world('globe', 'CONTINENTS, PLACES, MARKS, PORTS, ROADS, SAIL, GATES, BRIDGES, WAYS, NATION, NAMES, outside, height, nearby, road, deck, region, cold, wood, landOf', { ...math, ...noise, ...story, ...great, ...lands, ...atlas, ...geography }, s => slice(s, 'export const DEG'));
const land = world('land', 'PLACE, RAVINES, BRIDGE, RIVER, LAKES, BARRIER, SCAR, PASS, ROADS, NAMES, ground, floor, region, road, wet, wood, cold, covered', { ...math, ...noise, GLOBE: globe }, s => slice(s, 'const { outside }'));
const south = world('south', 'TOWER_RY, OAK_RY, AT, HUNTS_AT', { ...math, ...land }, s => slice(s, 'const around', 'const VIOLET'));
const regions = world('regions', 'BARN, SPOTS', { ...math, ...land, ...south }, s => slice(s, 'const at', 'const fires'));
const woods = load('world/woods', 'FRONT, TREE', math, s => s.split('\n').find(l => l.startsWith('export const START')));
const zones = world('zones', 'TP, CRYPT, PLAIN, ISLE, WAY, HOLLOW_AT, FRONT, TREE', { ...math, ...woods }, s =>
  slice(s, 'const TP', 'export function crypt') + slice(s, 'export const PLAIN', 'export function plain') + slice(s, 'const ISLE', 'export function hollow'));
const chapters = load('story/chapters', 'CAPITULOS');
const campaign = load('campaign', 'playable', {}, s => s.split('\n').filter(l => l.startsWith('export const playable')).join('\n'));
const spots = world('chapterspots', 'ELSEWHERE, BUNKER, CHAPTER_SPOTS', { ...globe, ...chapters, ...campaign, placeOf: cod => [...globe.PLACES, ...globe.MARKS].find(p => p.cod === cod) }, s => slice(s, 'export const ELSEWHERE'));
const sites = world('sites', 'SITES, ROOM');
const entries = world('dungeons', 'ENTRIES', land, s => s.split('\n').find(l => l.startsWith('export const ENTRIES')));
const ambience = world('ambience', 'FLOAT, CLIMES, ELSE, HOURS, quarters, climate', { ...math, ...lands, ...globe }, s => slice(s, 'const O'));
const life = load('combat/wild/life', 'WHO, OLD, FAR_', {}, s => slice(s, 'const WHO', '/** the shape'));
const outer = world('outer', 'VIEW, SKIN, BEDS, HUBS', {}, s => s.split('\n').filter(l => /^(export )?const (VIEW|SKIN|BEDS|HUBS) =/.test(l)).join('\n'));
const parts = world('parts', 'PALE, STONE', {}, s => s.split('\n').find(l => l.startsWith('export const ') && l.includes('PALE =')));
const primitive = kind => (...args) => ({ kind, args });
const vistas = world('vistas', 'vistas', {
  ...math, ...land, ...parts, THREE: { Mesh: class { constructor(geometry) { this.geometry = geometry; } } },
  mergeGeometries: list => list, M4: (...args) => args, box: primitive('box'), cyl: primitive('cyl'),
  cone: primitive('cone'), arch: primitive('arch'), tower: primitive('tower'),
  crag: (...args) => ({ applyMatrix4: transform => ({ kind: 'crag', args, transform }) }),
  turn: (shape, ...transform) => [{ ...shape, transform }],
}, s => slice(s, 'const OLD'));
const vistaSolids = [];
const vistaGeometry = vistas.vistas({ solid: (_zone, collider) => vistaSolids.push(collider) }).map(m => m.geometry);

const gd = JSON.stringify;
const write = (file, data) => {
  let out = 'extends RefCounted\n\n# Dados de vatBattles 0d488df: tools/extract_world_data.mjs.\n';
  for (const [id, value] of Object.entries(data)) {
    if (!value || typeof value !== 'object') out += 'const ' + id + ' = ' + gd(value) + '\n';
    else if (Array.isArray(value)) out += 'const ' + id + ' = [\n' + value.map(v => '\t' + gd(v) + ',').join('\n') + '\n]\n';
    else out += 'const ' + id + ' = {\n' + Object.entries(value).map(([k, v]) => '\t' + gd(k) + ': ' + gd(v) + ',').join('\n') + '\n}\n';
  }
  writeFileSync(new URL(file + '.gd', target), out);
};
const pick = (obj, keys) => Object.fromEntries(keys.split(' ').map(k => [k, obj[k]]));
write('land_data', pick(land, 'PLACE RAVINES BRIDGE RIVER LAKES BARRIER SCAR PASS ROADS NAMES'));
write('lands_data', { ...pick(lands, 'TERRAS AIRS'), ...pick(story, 'SPINES RIVERS') });
write('globe_data', { ...pick(globe, 'CONTINENTS PLACES MARKS PORTS ROADS SAIL GATES BRIDGES WAYS NATION NAMES'),
  ...pick(great, 'GREAT PYRAMIDS POND'), FORGE_PATH: great.FM.path });
write('south_data', south);
write('regions', regions);
write('zones_data', zones);
write('chapterspots_data', spots);
write('ambience_data', { ...pick(ambience, 'FLOAT CLIMES HOURS'), OTHER: ambience.ELSE, ...life });
write('outer_data', outer);
write('clear_data', { ROOM: sites.ROOM, POINTS: [...sites.SITES, ...entries.ENTRIES].map(([kind, id, x, z]) => [kind, id, x, z]) });
write('vistas', { VISTAS: vistaGeometry, SOLIDS: vistaSolids });

const samples = [[0, 0], [0, 420], [24, 368], [-330, -190], [76, 975], [218, 727], [250, 718],
  [-560, 96], [-560.001, 96], [559.999, 52], [560.001, 52], [52, 1440], [52, 1440.001],
  [24400, -19160], [-24400, 16440],
  ...Object.values(lands.TERRAS).flatMap(t => t.at),
  ...globe.PLACES.flatMap(p => p.great || p.story ? [[p.x, p.z], [p.x + 23.25, p.z - 36.5]] : []),
  ...globe.BRIDGES.map(b => [b.x, b.z]), ...Object.values(globe.PORTS).map(p => [p.x, p.z])];
const fixtures = samples.map(([x, z]) => {
  const c = ambience.climate(x, z, .74);
  return [x, z, land.ground(x, z), land.region(x, z), land.floor(x, z), land.wet(x, z), land.wood(x, z), land.cold(x, z),
    c.land || '', c.hue, c.mist, c.sat, c.line, c.aurora, land.covered(x, z)];
});
writeFileSync(new URL('../../tests/world_terrain_cases.json', target), '[\n' + fixtures.map(row => '  ' + JSON.stringify(row)).join(',\n') + '\n]\n');
