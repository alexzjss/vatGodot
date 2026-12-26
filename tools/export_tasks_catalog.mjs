import { execFileSync } from 'node:child_process';
import { mkdir, writeFile } from 'node:fs/promises';
import { join, relative, resolve } from 'node:path';
import { loadCombat } from './load_combat_source.mjs';

const root = resolve(import.meta.dirname, '..');
const source = resolve(process.argv[2] ?? join(root, '../vatBattles'));
const output = resolve(process.argv[3] ?? join(root, 'assets/data'));
const classes = new Map();
const exported = {
  'src/combat/ato1/pecado.js': ['COUNT', 'ENDS', 'ONI_MOVES', 'VISIT', 'RUA'],
  'src/combat/square.js': ['MOVES', 'PLACES', 'LINE', 'DOOR', 'STEP', 'STREETS'],
  'src/combat/castle.js': ['MOVES', 'HALL', 'STAIR'],
  'src/combat/hall.js': ['bay', 'GATES', 'MOON'],
};
const combat = loadCombat(source, (file, code) => {
  const path = relative(source, file);
  if (!path.startsWith('src/combat/')) return code;
  const names = [...code.matchAll(/^(?:export )?class (\w+)\b/gm)].map(m => m[1]);
  if (names.length) {
    code += '\n' + names.map(name => `globalThis.__vatTaskSource.set(${name}, ${JSON.stringify(path)});`).join('\n');
  }
  if (exported[path]) code += `\nexport { ${exported[path].join(', ')} };`;
  return code;
});

globalThis.__vatTaskSource = classes;
const { BOSSES } = await combat('bosses');
const { DIFF } = await combat('tuning');
const peculiar = await combat('ato1/pecado');
const square = await combat('square');
const castle = await combat('castle');
const hall = await combat('hall');
delete globalThis.__vatTaskSource;

function leg(row) {
  if (!row) return null;
  const { task, script, to, ...data } = row;
  return {
    ...data, ...(task && { task: task.name }), ...(script && { scene: script.name }),
    ...(to && { to: leg(to) }),
  };
}

const number = '(\\d*\\.\\d+|\\d+)';
function readNumber(method, pattern) {
  const match = Function.prototype.toString.call(method).match(pattern);
  if (!match) throw new Error(`Parâmetro ausente em ${method.name}: ${pattern}`);
  return Number(match[1]);
}

function frameLength(task) {
  return readNumber(task.prototype.frame, new RegExp(`return t > ${number}`));
}

function cue(method, key) {
  return readNumber(method, new RegExp(`['"]${key}['"], ${number},`));
}

function duel(boss, intro, outro, rules = {}) {
  return {
    archetype: 'duel_phases', intro, outro,
    victory: { when: 'boss_yield', delay: frameLength(boss.task), next: leg(boss.task.prototype.next.call(rules.next_context)) },
    defeat: { when: 'player_down' },
    ...rules.extra,
  };
}

const ward = BOSSES.castle.tune;
const muster = BOSSES.muster.tune;
const bruce = hall.Duelist.prototype;
const contempt = BOSSES.mamon.task.prototype;
const turned = BOSSES.sick_thomas.task.prototype;
const dialogue = (at, who, line) => [at, 'dialogue', { who, line }];

const definitions = {
  pecado: {
    archetype: 'waves',
    waves: [{
      count: peculiar.COUNT, initial: [[0, -6, 0], [-4, -8, 0], [4, -8, 0]],
      first_gap: 2, gap: 1.6, active_limit: 3,
    }],
    pool: 3, moves: peculiar.ONI_MOVES,
    entry: { points: peculiar.ENDS.map(([x, z]) => [x, 0, z]), furthest: 2, z_scale: .55, x_limit: peculiar.RUA.x - 1.5 },
    bounds: [peculiar.RUA.x - .6, peculiar.RUA.z - .6],
    victory: { when: 'waves_cleared', delay: 3.8, next: leg(peculiar.VISIT()) },
    defeat: { when: 'player_down' },
    outro: [[.6, 'dialogue', { line: 'Acabaram. Por enquanto.' }], [2.8, 'darken']],
  },
  square: {
    archetype: 'waves',
    waves: [{
      count: BOSSES.square.tune.guards, initial: square.LINE, first_gap: 0,
      gap: BOSSES.square.tune.gapIn, down_gap: 1, active_limit: 3,
    }],
    pool: 4, moves: square.MOVES,
    entry: { points: square.STREETS.map(p => p.toArray()), furthest: 2, furthest_weight: .6, goal_radius: 11.5 },
    citizens: {
      places: square.PLACES, route: [square.STEP, square.DOOR].map(p => p.toArray()),
      speed: 5, pace: [.92, 1.08], delay: .25, arrival: .5,
      hunt_speed: 3.4, hunt_reach: 1.7, hunt_recover: .12,
    },
    victory: { when: 'waves_and_citizens_resolved', delay: 6.2, next: {
      boss: 'one', arena: 'city', retry: 'Tentar de novo a partir de The One',
    } },
    defeat: { when: 'player_down_or_all_citizens_lost' },
    outro: [[.7, 'bell'], [1.6, 'arena_phase', { index: 1 }], [2.2, 'bell'],
      [2.4, 'phase_card', { title: 'O sino dobra', line: 'Avisaram a ele' }], [3.7, 'bell'], [5.2, 'darken']],
  },
  castle: {
    archetype: 'waves', pool: 4, moves: castle.MOVES,
    waves: [{
      count: ward.groups[0], initial: [[0, -5.5, 0], [-3.4, -4, .5], [3.5, -6.6, -.4]],
    }, {
      count: ward.groups[1], initial: [], starts_at_live: 1, first_gap: 1.5,
      gap: ward.gapIn, down_gap: .5, active_limit: 3,
    }],
    entry: { pattern: 'lanes', points: [castle.STAIR.toArray()], goals: [[0, 0, castle.HALL.z - 2.4]],
      from_jitter_x: .6, goal_jitter_x: 2.6 },
    bounds: [castle.HALL.x - .75, castle.HALL.z - .75], passing_z: castle.HALL.z - 1,
    victory: { when: 'waves_cleared', delay: frameLength(castle.Ward), next: leg(castle.Ward.prototype.next()) },
    defeat: { when: 'player_down' },
    outro: [[.9, 'knock'], [1.2, 'dungeon_dim'], [1.7, 'knock'], [2.3, 'knock'], [2.5, 'roar'], [3.3, 'darken']],
  },
  muster: {
    archetype: 'waves', pool: muster.at + 1, moves: hall.Muster.prototype.moves,
    waves: [{
      count: muster.all,
      initial: Array.from({ length: muster.first }, (_, i) => [(i - (muster.first - 1) / 2) * 4.2, -5 - (i % 2), 0]),
      first_gap: 0, gap: muster.gapIn, down_gap: .5, active_limit: muster.at,
    }],
    entry: { pattern: 'lanes', points: hall.GATES.map(i => hall.bay(i, 17.6).toArray()),
      goals: hall.GATES.map(i => hall.bay(i, 8.6).toArray()), goal_jitter_z: 1.4 },
    intro: { on_leg: true, duration: cue(hall.Muster.prototype.enter, 'go'), player: [0, 0, 9.5],
      walk: { speed: -2, until: 2.6, stop_z: 4.5 },
      cues: [[1.9, 'army_raised'], [2.4, 'phase_card'], [2.7, 'army_step']] },
    victory: { when: 'waves_cleared', delay: frameLength(hall.Muster), next: leg(hall.Muster.prototype.next()) },
    defeat: { when: 'player_down' },
    outro: [[.9, 'army_raised'], [1.5, 'army_lowered'], dialogue(1.9, 'Bruce', 'Chega. Este é meu.'), [3.4, 'darken']],
  },
  bruce: duel(BOSSES.bruce, {
    on_leg: true, duration: cue(bruce.enter, 'go'), boss: [0, 0, -5.5], player: [0, 0, 4.5],
    cues: [dialogue(.8, 'Bruce', 'Seis homens. Ele só mandou seis.'), [2.5, 'phase_card']],
    queue: ['three', 'knives'], wait: .2,
  }, [
    dialogue(.3, 'Bruce', 'Você bate como quem tem gente esperando. Desça, então. Ela não é mais ela mesma.'),
    [1.2, 'army_lowered'], [2.7, 'boss_departed'], [3.4, 'door_open'], [5.6, 'darken'],
  ], {
    next_context: { leg: true }, extra: { next_mode: 'castle', ambient: { phase: 1, first: 3, every: [4, 7], cue: 'army_step' } },
  }),
  mamon: duel(BOSSES.mamon, {
    duration: cue(contempt.enter, 'go'), boss: [0, 0, -5], boss_hidden: true, wait: .7,
    cues: [[0, 'sky_open'], [.5, 'phase_card'], [2.1, 'eyes_closed'], [2.55, 'landing_ray'],
      [2.62, 'boss_arrived'], dialogue(4.8, 'Mamon', 'Aquele foge de tudo. E vocês o deixaram ir.'),
      [7.4, 'show'], [8.1, 'demonstration'], dialogue(8.7, 'Mamon', 'Me mostre alguma coisa. Um braço é mais do que você precisa.')],
  }, [
    [.9, 'boss_behind', { distance: 1.35 }], dialogue(1.7, 'Mamon', 'Chega. Você ainda não está maduro.'),
    dialogue(4.4, 'Mamon', 'Viva um pouco mais. Seria um desperdício colher você agora.'),
    [5.6, 'farewell'], [7.3, 'boss_departed'], [7.75, 'sky_closed'], [9, 'bell'], [10.6, 'darken'],
  ], { extra: { vanish_on_win: true } }),
};

for (const id of ['sick_thomas', 'sick_shinkai', 'sick_mikhail']) {
  const boss = BOSSES[id];
  definitions[id] = duel(boss, {
    duration: cue(turned.step, 'go'), boss: [0, 0, -1.6], player: [.6, 0, 3.6], wait: .7,
  }, [
    [1.8, 'sickness_leaves'], [3.7, 'bell'],
    [4, 'dialogue', { actor: boss.hero, line: 'Minha cabeça... aquilo era eu?' }],
    [6.4, 'beast_calm'], [7.6, 'dialogue', { actor: 'player', line: 'Escuta. Parou de chorar.' }], [9.8, 'darken'],
  ], { extra: { story_opponent: boss.hero, eye_fade: [2, 3.6], cough_attack: 'cough' } });
}

// Use constructor identity, not its name: world, hunts and campaign reuse names.
const bosses = Object.entries(BOSSES).filter(([, boss]) => typeof boss.task === 'function')
  .map(([bossId, boss]) => {
    const file = classes.get(boss.task);
    if (!file) throw new Error(`Origem da task não encontrada: ${bossId} (${boss.task.name})`);
    const scope = file.match(/\/combat\/(ato[123]|hunts|wild)\//)?.[1]
      ?? (/\/(coliseum|coliseumFighters|frontier|rhadamanthus|court|sirius)\.js$/.test(file) ? 'frontier' : 'root');
    const { arena, legs, phases, phase, tune, goal, shield } = boss;
    return [bossId, {
      id: boss.task.name, source: file, scope, arena, legs, phases, phase, tune, goal, shield,
      ...definitions[bossId],
    }];
  });

await mkdir(output, { recursive: true });
const source_commit = execFileSync('git', ['-C', source, 'rev-parse', 'HEAD'], { encoding: 'utf8' }).trim();
await writeFile(join(output, 'tasks.json'), JSON.stringify({
  source_commit, difficulty: DIFF, bosses: Object.fromEntries(bosses),
}, null, 2) + '\n');
console.log(`${bosses.length} registros de origem; ${Object.keys(definitions).length} definições executáveis.`);
