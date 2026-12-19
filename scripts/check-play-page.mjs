import { readFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';

const html = readFileSync('play.html', 'utf8');
const scripts = [...html.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script>/gi)];
const modules = scripts.filter((match) => /\btype\s*=\s*["']module["']/i.test(match[1]));
if (modules.length !== 1) {
  throw new Error(`Expected exactly one inline module script in play.html; found ${modules.length}.`);
}
const result = spawnSync(process.execPath, ['--check', '--input-type=module', '-'], {
  input: modules[0][2],
  encoding: 'utf8',
});
if (result.status !== 0) {
  process.stderr.write(result.stderr || result.stdout || 'Module syntax check failed.\n');
  process.exit(result.status || 1);
}
const ids = [...html.matchAll(/\bid=["']([^"']+)["']/g)].map((match) => match[1]);
const counts = new Map();
for (const id of ids) counts.set(id, (counts.get(id) || 0) + 1);
const duplicates = [...counts].filter(([, count]) => count > 1).map(([id]) => id);
if (duplicates.length) throw new Error('Duplicate static IDs: ' + duplicates.join(', '));
console.log(`play.html module syntax passed; checked ${ids.length} static IDs with no duplicates.`);
