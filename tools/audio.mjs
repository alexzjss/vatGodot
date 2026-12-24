// Renders the web game's synthesised sound (effects and each boss's theme, per phase) into .ogg files.
// Usage: node tools/audio.mjs <path to vatBattles>   (needs ffmpeg and a Chromium that Playwright can launch)
import { writeFileSync, mkdirSync, unlinkSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';

const WEB = resolve(process.argv[2] || '../vatBattles'), OUT = resolve(import.meta.dirname, '../assets/audio');
const { createServer } = await import(pathToFileURL(`${WEB}/node_modules/vite/dist/node/index.js`).href);
let chromium;
try { ({ chromium } = await import('playwright')); }
catch { ({ chromium } = createRequire(execFileSync('npm', ['root', '-g']).toString().trim() + '/x.js')('playwright')); }
const vite = await createServer({ root: WEB, logLevel: 'error', server: { port: 5199, hmr: false, watch: null } });
await vite.listen();
const browser = await chromium.launch(), page = await browser.newPage();
await page.route('**/blank.html', r => r.fulfill({ contentType: 'text/html', body: '<!DOCTYPE html>' }));
await page.goto('http://localhost:5199/blank.html');
mkdirSync(OUT, { recursive: true });

await page.evaluate(async () => {
  const { Audio } = await import('/src/core/audio.js'), score = await import('/src/audio/score.js');
  const RATE = 32000;
  window.THEMES = Object.keys(score.THEMES);
  window.render = async (kind, name, level, args) => {
    let ctx, len, loop = 0;
    if (kind === 'music') {
      const s = name === 'menu' ? 15 / 72 : 15 / score.bpm(level, name); loop = s * 128; len = loop + 3;
    } else len = name === 'boom' || name === 'roar' || name === 'ultimate' || name === 'bell' || name === 'sting' ? 4.5 : 2.2;
    window.AudioContext = function () { return ctx = new OfflineAudioContext(1, Math.ceil(len * RATE), RATE); };
    const a = new Audio(); a.vol = { sfx: .8, music: .8 }; a.start(); a.wind && (a.wind.gain.value = 0);
    if (kind === 'music') { const s = loop / 128; for (let n = 0; n < 128; n++) score.seq(a, n, n * s, name === 'menu' ? 0 : level, s, name); }
    else a[name](...args);
    const buf = await ctx.startRendering(), d = buf.getChannelData(0);
    let n = d.length;
    if (loop) { n = Math.round(loop * RATE); for (let i = n; i < d.length; i++) d[i - n] += d[i]; } // the tail rings on into the start
    else { while (n > 1 && Math.abs(d[n - 1]) < .002) n--; }
    let peak = 0; for (let i = 0; i < n; i++) peak = Math.max(peak, Math.abs(d[i]));
    const k = peak > .97 ? .97 / peak : 1;
    const pcm = new Int16Array(n); for (let i = 0; i < n; i++) pcm[i] = d[i] * k * 32767;
    const head = new DataView(new ArrayBuffer(44)), str = (o, t) => [...t].forEach((c, i) => head.setUint8(o + i, c.charCodeAt(0)));
    str(0, 'RIFF'); head.setUint32(4, 36 + n * 2, true); str(8, 'WAVEfmt '); head.setUint32(16, 16, true); head.setUint16(20, 1, true); head.setUint16(22, 1, true); head.setUint32(24, RATE, true); head.setUint32(28, RATE * 2, true); head.setUint16(32, 2, true); head.setUint16(34, 16, true); str(36, 'data'); head.setUint32(40, n * 2, true);
    const blob = new Blob([head.buffer, pcm.buffer]);
    return await new Promise(res => { const r = new FileReader(); r.onload = () => res(r.result.split(',')[1]); r.readAsDataURL(blob); });
  };
});

async function save(file, kind, name, level, args = []) {
  const b64 = await page.evaluate(([k, n, l, a]) => window.render(k, n, l, a), [kind, name, level, args]);
  const wav = `${OUT}/${file}.wav`;
  writeFileSync(wav, Buffer.from(b64, 'base64'));
  execFileSync('ffmpeg', ['-loglevel', 'error', '-y', '-i', wav, '-c:a', 'libvorbis', '-q:a', '3', `${OUT}/${file}.ogg`]);
  unlinkSync(wav);
}

const SFX = { swing: ['swing', 0], swing_heavy: ['swing', 1], hit: ['hit', 0], hit_heavy: ['hit', 1], hit_bolt: ['hit', 1, 'Lightning'], parry: ['parry', 0], guard: ['guard'], tell: ['tell', 0], tell_red: ['tell', 1], dodge: ['dodge', 0], hurt: ['hurt'], punch: ['punch'], boom: ['boom', 1], wave: ['wave'], vanish: ['vanish'], roar: ['roar'], break: ['break_'], aura: ['aura'], ultimate: ['ultimate'], cut: ['cut'], land: ['land', .5], step: ['footfall', 1], glass: ['glass', 1], splash: ['splash', 1], thunder: ['thunder', 1], zap: ['zap', .8], bell: ['bell'], ui: ['ui', 0], ui_ok: ['ui', 1], win: ['sting', 'win'], lose: ['sting', 'lose'], phase: ['sting', 'phase'], vs: ['sting', 'vs'] };
for (const [file, [fn, ...args]] of Object.entries(SFX)) await save(file, 'sfx', fn, 0, args);
console.log(Object.keys(SFX).length, 'effects');
const themes = await page.evaluate(() => window.THEMES), bosses = JSON.parse((await import('node:fs')).readFileSync(resolve(OUT, '../data/bosses.json')));
await save('music_menu', 'music', 'menu', 0);
const wanted = Object.keys(bosses).filter(id => themes.includes(id)), done = {};
for (const id of [...wanted, 'base']) for (const l of [1, 2, 3]) await save(`music_${id}_${l}`, 'music', id, l);
console.log(wanted.length + 1, 'themes');
await browser.close(); await vite.close();
