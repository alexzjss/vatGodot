import { globSync, readFileSync } from 'node:fs';
import { registerHooks } from 'node:module';
import { dirname, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

export function loadCombat(source, transform = (_, code) => code) {
  const sourceUrl = pathToFileURL(source + '/').href;
  const globals = /import\.meta\.glob\('([^']+)'(?:, (\{[^}]+\}))?\)/g;
  registerHooks({
    load(url, context, next) {
      if (!url.startsWith(sourceUrl)) return next(url, context);
      if (url.endsWith('.css')) return { format: 'module', shortCircuit: true, source: '' };
      if (url.includes('?worker')) return { format: 'module', shortCircuit: true, source: 'export default class {}' };
      const loaded = next(url, context);
      if (!url.endsWith('.js') || !loaded.source) return loaded;
      const imports = [];
      const code = String(loaded.source).replace(globals, (_, pattern, options = '') => {
        const alternatives = pattern.match(/^(.*)\{([^}]+)\}(.*)$/);
        const patterns = alternatives ? alternatives[2].split(',').map(p => alternatives[1] + p + alternatives[3]) : [pattern];
        const folder = dirname(fileURLToPath(url));
        return '{' + patterns.flatMap(p => {
          return globSync(p, { cwd: folder }).map(file => {
            const key = p.startsWith('./') ? './' + file.replace(/^\.\//, '') : file;
            const dest = pathToFileURL(resolve(folder, key)).href;
            if (!options.includes('eager: true')) return `${JSON.stringify(key)}: () => import(${JSON.stringify(dest)})`;
            if (key.endsWith('.json')) return `${JSON.stringify(key)}: ${readFileSync(fileURLToPath(dest), 'utf8')}`;
            const alias = '__glob' + imports.length;
            imports.push(`import * as ${alias} from ${JSON.stringify(dest)};`);
            return `${JSON.stringify(key)}: ${alias}`;
          });
        }).join(',') + '}';
      });
      return { ...loaded, source: imports.join('\n') + '\n' + transform(fileURLToPath(url), code) };
    },
  });
  return name => import(new URL('src/combat/' + name + '.js', sourceUrl));
}
