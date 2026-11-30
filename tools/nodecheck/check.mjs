import { Lua } from '@luau-rs/luau';
import fs from 'node:fs';
import path from 'node:path';

const root = path.resolve('../../');
const srcDir = path.join(root, 'src');
const files = [];
(function walk(dir) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(p);
    else if (entry.name.endsWith('.luau')) files.push(p);
  }
})(srcDir);

const extra = process.argv.slice(2);
const targets = extra.length ? extra.map(f => path.resolve(f)) : files;

const lua = await Lua.create({ sandbox: false });
let ok = 0, failed = 0;
for (const file of targets.sort()) {
  const source = fs.readFileSync(file, 'utf8');
  try {
    // load() memberi pesan error dengan nomor baris (compile() hanya jumlah).
    lua.load(source, { name: path.relative(root, file) });
    ok++;
  } catch (e) {
    failed++;
    const msg = String(e.message || e);
    console.log(`SYNTAX FAIL: ${path.relative(root, file)}\n  ${msg.split('\n').slice(0, 8).join('\n  ')}`);
  }
}
console.log(`\nLuau compile: ${ok} ok, ${failed} gagal dari ${targets.length} file`);
process.exit(failed ? 1 : 0);
