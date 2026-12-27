import { writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { loadCombat } from './load_combat_source.mjs';

const source = resolve(process.argv[2] ?? '../vatBattles');
const dest = resolve(process.argv[3] ?? 'assets/data');
const extra = {
  'wild/task': ['FOES', 'HOUR', 'HELD'],
  'court': ['MOVES'],
};
const combat = loadCombat(source, (file, code) => {
  const key = file.slice(source.length + '/src/combat/'.length, -3);
  return extra[key] ? code + '\nexport { ' + extra[key].join(', ') + ' };' : code;
});
await combat('bosses');
const { TUNE, DIFF } = await combat('tuning');
const { CASES, FIVE } = await combat('hunts/camp');
const { HUNTS, ROUTES } = await combat('hunts/index');
const { HudsonWoods } = await combat('hunts/hudson');
const { COLISEUM, ORDER, BARRED } = await combat('coliseum');
const { FIGHTERS } = await combat('coliseumFighters');
const { FRONTIER } = await combat('frontier');
const { MOVES } = await combat('court');
const { WILD } = await combat('wild/bosses');
const { KINDS } = await combat('wild/foes');
const { FOES, HOUR, HELD } = await combat('wild/task');
const { SPOTS } = await combat('../world/wild/regions');
const { DECKS } = await combat('../world/hunts/swamp');

function write(name, data) {
  const body = JSON.stringify(data, (_, v) => {
    if (typeof v === 'function') return undefined;
    if (v?.isVector3) return v.toArray();
    return v;
  }, 2);
  writeFileSync(resolve(dest, name + '.json'), body + '\n');
}

function rows(records) {
  return Object.fromEntries(Object.entries(records).map(([id, b]) => [id, {
    name: b.name, task: b.task?.name, arena: b.arena, phases: b.phases, tune: b.tune,
    then: b.then, goal: b.goal, attacks: Object.keys(b.attacks ?? {}),
  }]));
}

const routes = Object.fromEntries(Object.entries(ROUTES).map(([id, r]) =>
  [id, { ...r, task: r.task.name }]));
write('hunts', {
  cases: CASES, initial_cases: FIVE, routes, bosses: rows(HUNTS), tune: TUNE.hunts,
  river: { ...HudsonWoods.prototype.next(), task: 'HudsonRiver' },
  swamp_decks: DECKS, damage_multiplier: DIFF.dmg,
});
const fighters = rows(COLISEUM);
for (const [id, row] of Object.entries(fighters)) {
  row.ring = COLISEUM[id].ring;
  row.mind = FIGHTERS[id]?.mind;
  row.bout = COLISEUM[id].bout;
}
write('coliseum', {
  order: ORDER, bouts: ORDER.slice(0, -1), final: ORDER.at(-1),
  barred: BARRED, fighters, frontier: rows(FRONTIER), gate_moves: MOVES,
  damage_multiplier: DIFF.dmg,
});
write('wild_encounters', {
  bosses: rows(WILD), kinds: KINDS, groups: FOES.map(group =>
    HELD.includes(group) ? { ...group, until_chapter: 'pecado' } : group), chapter_hours: HOUR,
  return_points: { sata: [SPOTS.fire.x, SPOTS.fire.y, SPOTS.fire.z + 7],
    mamonwild: [SPOTS.plaza.x, SPOTS.plaza.y, SPOTS.plaza.z + 19] },
});
console.log(`${CASES.length} contratos; ${ORDER.length} lutadores; ${FOES.length} grupos do mundo aberto.`);
