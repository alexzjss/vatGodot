import { execFileSync } from 'node:child_process';
import { mkdir, writeFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';
import { loadCombat } from './load_combat_source.mjs';

const root = resolve(import.meta.dirname, '..');
const source = resolve(process.argv[2] ?? join(root, '../vatBattles'));
const output = resolve(process.argv[3] ?? join(root, 'assets/data'));
const web = loadCombat(source);
const { BOSSES } = await web('bosses');
const { LAST } = await web('last');
const { MINDS } = await web('mind');
const { DIFF, TUNE } = await web('tuning');
const commit = execFileSync('git', ['-C', source, 'rev-parse', 'HEAD'], { encoding: 'utf8' }).trim();
function data(value) {
  if (typeof value === 'function') return { $js: value.name || null };
  if (typeof value === 'number' && !Number.isFinite(value)) return { $number: String(value) };
  if (Array.isArray(value)) return value.map(data);
  if (value && typeof value === 'object') {
    return Object.fromEntries(Object.entries(Object.getOwnPropertyDescriptors(value))
      .filter(([, descriptor]) => descriptor.enumerable && (!('value' in descriptor) || descriptor.value !== undefined))
      .map(([key, descriptor]) => [key, 'value' in descriptor
        ? data(descriptor.value) : { $getter: descriptor.get?.name ?? null, $setter: descriptor.set?.name ?? null }]));
  }
  return value;
}
await mkdir(output, { recursive: true });
const write = (name, value, indent) => writeFile(join(output, name + '.json'), JSON.stringify(data(value), null, indent) + '\n');
const bosses = Object.entries(BOSSES).map(([id, boss]) => [id, data({
  ...boss,
  clips: Object.fromEntries(Object.entries(boss.clips).map(([key, clip]) =>
    [key, clip && Object.fromEntries(Object.entries(clip).filter(([, value]) => typeof value === 'number' || typeof value === 'boolean'))])),
})]);
await writeFile(join(output, 'bosses.json'), '{\n' + bosses.map(([id, boss]) =>
  `  ${JSON.stringify(id)}: {\n${Object.entries(boss).map(([key, value]) =>
    `    ${JSON.stringify(key)}: ${JSON.stringify(value)}`).join(',\n')}\n  }`).join(',\n') + '\n}\n');
await write('boss_tuning', { source_commit: commit, DIFF, TUNE, MINDS, LAST: { ...LAST },
  reaction: { gravity: 24, poise: 4, crush: 3.5, iron: 3, wall: 8 } }, 2);
console.log(`${Object.keys(BOSSES).length} chefes/inimigos; ${Object.values(BOSSES).reduce((n, b) => n + Object.keys(b.attacks).length, 0)} ataques.`);
