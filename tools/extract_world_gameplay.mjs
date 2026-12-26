import { readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { runInNewContext } from 'node:vm';

const source = resolve(process.argv[2] || '../vatBattles');
const src = name => pathToFileURL(resolve(source, 'src', name + '.js'));
const value = (name, key, context = {}) => {
  const code = readFileSync(src('combat/wild/' + name), 'utf8');
  const declaration = new RegExp('(?:^|\\n)(?:export )?const ' + key + ' = ', 'm').exec(code);
  if (!declaration) throw new Error(name + ': ' + key);
  const tail = code.slice(declaration.index + declaration[0].length);
  const expression = tail.slice(0, tail.indexOf(';'));
  return runInNewContext('(' + expression + ')', context);
};
const [data, relics, horses, life, foes] = await Promise.all(
  ['data', 'relics', 'horses', 'life', 'foes'].map(name => import(src('combat/wild/' + name))),
);
const groups = data.GROUPS.map(({ when, ...group }) => when ? { ...group, when: 'open' } : group);
const notes = { ...data.NOTES };
const [sites, land] = await Promise.all(['sites', 'land'].map(name => import(src('world/wild/' + name))));
const secrets = readFileSync(src('combat/wild/secrets'), 'utf8');
runInNewContext(secrets.slice(secrets.indexOf('NOTES.cache ='), secrets.indexOf('const chestBody')), {
  NOTES: notes, SITES: sites.SITES, NAMES: land.NAMES, region: land.region,
});
const tables = { ...data, GROUPS: groups, NOTES: notes, RELICS: relics.RELICS, HORSES: horses.LOST, ANIMALS: life.S_, ENEMIES: foes.KINDS,
  LOOT_SECRET: value('secrets', 'LOOT'), TITHE: value('secrets', 'TITHE'), PIT: value('secrets', 'PIT'),
};
for (const key of ['ATTR', 'TREE', 'MATS', 'STEPS', 'MAKE', 'PRICE', 'STOCK', 'WARES']) tables[key] = value('progress', key);
tables.BREW = value('brew', 'BREW');
const save = await import(src('combat/wild/save'));
tables.BLANK = save.blank();
const format = (name, data) => 'const ' + name + ' = ' + JSON.stringify(data, null, '\t');
writeFileSync(new URL('../scripts/world/gameplay_data.gd', import.meta.url),
  'extends RefCounted\n\n# tools/extract_world_gameplay.mjs\n' + Object.entries(tables).map(([key, data]) => format(key, data)).join('\n') + '\n');
