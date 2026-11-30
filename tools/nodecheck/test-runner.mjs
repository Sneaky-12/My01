// Menjalankan test Luau murni (tanpa Roblox API) memakai @luau-rs/luau.
// require("./mock/X") di-resolve ke tests/mock/X.luau.
import { Lua } from '@luau-rs/luau';
import fs from 'node:fs';
import path from 'node:path';

const testFile = process.argv[2];
if (!testFile) {
  console.error('pemakaian: node test-runner.mjs <file-test.luau>');
  process.exit(2);
}

const root = path.resolve('../../');
const absolute = path.resolve(testFile);

const lua = await Lua.create({ sandbox: false });
lua.loadLibraries('all');

// Prelude mock Roblox (Vector3, Color3, Random, typeof, task).
const preludePath = path.join(root, 'tests', 'mock', 'roblox_prelude.luau');
if (fs.existsSync(preludePath)) {
  lua.load(fs.readFileSync(preludePath, 'utf8'), { name: preludePath }).call();
}

lua.globals.set('print', lua.createFunction((...args) => {
  console.log(args.map((a) => (typeof a === 'string' ? a : String(a))).join('\t'));
}));

const loaded = new Map();
lua.globals.set('require', lua.createFunction((name) => {
  const key = String(name);
  if (loaded.has(key)) return loaded.get(key);
  const rel = key.replace(/^\.\//, '');
  const candidates = [
    path.join(root, 'tests', rel + '.luau'),
    path.join(root, 'tests', 'mock', rel + '.luau'),
  ];
  const target = candidates.find((p) => fs.existsSync(p));
  if (!target) throw new Error('modul tidak ditemukan: ' + key);
  const [value] = lua.load(fs.readFileSync(target, 'utf8'), { name: target }).call();
  loaded.set(key, value);
  return value;
}));

try {
  lua.load(fs.readFileSync(absolute, 'utf8'), { name: absolute }).call();
  console.log('\nSemua test lulus.');
  process.exit(0);
} catch (e) {
  console.error('\nTEST GAGAL:', e.message || e);
  process.exit(1);
}
