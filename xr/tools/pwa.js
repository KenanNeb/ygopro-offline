// Offline package: after a build, list every file in dist/ and write dist/sw.js, a service worker
// that keeps them all on the device. The version is a hash of the files' contents.
import { createHash } from 'node:crypto';
import { readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { isAbsolute, join, relative, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const TEMPLATE = fileURLToPath(new URL('./sw-template.js', import.meta.url));
// The card texts and scripts in parts (data/text/, data/script/) are kept as a duel reads them,
// not all at install: together they are tens of megabytes.
const SKIP = [/^sw\.js$/, /\.map$/, /(^|\/)\./, /^data\/(text|script)\//];

export function collectFiles(dir) {
  const out = [];
  const walk = d => {
    for (const name of readdirSync(d).sort()) {
      const full = join(d, name);
      if (statSync(full).isDirectory()) walk(full);
      else {
        const rel = relative(dir, full).split(sep).join('/');
        if (!SKIP.some(re => re.test(rel))) out.push(rel);
      }
    }
  };
  walk(dir);
  return out;
}

export function versionOf(dir, files) {
  const hash = createHash('sha256');
  for (const f of files) {
    hash.update(f);
    hash.update('\0');
    hash.update(readFileSync(join(dir, f)));
  }
  return hash.digest('hex').slice(0, 12);
}

export function renderServiceWorker(version, files, template = readFileSync(TEMPLATE, 'utf8')) {
  // index.html is listed as "./" too, so opening the bare folder address works offline.
  const list = ['./', ...files.filter(f => f !== 'index.html'), 'index.html'];
  return template.replace('__VERSION__', version).replace('__FILES__', JSON.stringify(list, null, 2));
}

export function writeServiceWorker(dir) {
  const files = collectFiles(dir);
  const version = versionOf(dir, files);
  writeFileSync(join(dir, 'sw.js'), renderServiceWorker(version, files));
  return { version, files };
}

export function offlinePackage() {
  let outDir = 'dist';
  return {
    name: 'ygopro-xr-offline',
    apply: 'build',
    configResolved(config) { outDir = isAbsolute(config.build.outDir) ? config.build.outDir : join(config.root, config.build.outDir); },
    closeBundle() {
      const { version, files } = writeServiceWorker(outDir);
      console.log(`offline package: ${files.length} files, version ${version}`);
    },
  };
}
