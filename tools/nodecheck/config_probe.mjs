// Validasi Config.luau dengan mock Roblox. Penilaian dilakukan di dalam Luau
// (bukan di JS) agar tipe tabel Luau tidak perlu dikonversi.
import { Lua } from '@luau-rs/luau';
import fs from 'node:fs';
import path from 'node:path';

const root = path.resolve('../../');
const lua = await Lua.create({ sandbox: false });
lua.loadLibraries('all');

lua.load(fs.readFileSync(path.join(root, 'tests/mock/roblox_prelude.luau'), 'utf8')).call();

const loaded = new Map();
lua.globals.set('require', lua.createFunction((name) => {
  const key = String(name);
  if (loaded.has(key)) return loaded.get(key);
  const p = path.join(root, 'tests/mock', key.replace(/^\.\//, '') + '.luau');
  const [value] = lua.load(fs.readFileSync(p, 'utf8'), { name: p }).call();
  loaded.set(key, value);
  return value;
}));

lua.globals.set('Config', lua.load(fs.readFileSync(path.join(root, 'tests/mock/Config.luau'), 'utf8')).call()[0]);

const [report, problems] = lua.execute(`
  local REQUIRED = { "Id", "Name", "Category", "Price", "Damage", "FireRate", "Range",
    "FalloffStart", "FalloffMin", "Spread", "SpreadAim", "AimTime", "AimZoom",
    "ReloadTime", "MagSize", "Speed", "Kickback", "Stats", "Colors", "ViewModel", "Description" }
  local STATS = { "Damage", "FireRate", "Range", "Mobility" }
  local issues = {}

  for _, def in Config.WEAPONS do
    local id = tostring(def.Id)
    for _, key in REQUIRED do
      if def[key] == nil then table.insert(issues, id .. ": field " .. key .. " hilang") end
    end
    if def.Price < 0 then table.insert(issues, id .. ": harga negatif") end
    if def.FalloffStart >= def.Range then table.insert(issues, id .. ": FalloffStart >= Range") end
    if def.FalloffMin <= 0 or def.FalloffMin > 1 then table.insert(issues, id .. ": FalloffMin di luar 0..1") end
    if def.SpreadAim > def.Spread then table.insert(issues, id .. ": SpreadAim > Spread") end
    if def.MagSize < 1 then table.insert(issues, id .. ": MagSize < 1") end
    if def.Speed <= 0 then table.insert(issues, id .. ": Speed <= 0") end
    for _, stat in STATS do
      local v = def.Stats[stat]
      if not v or v < 0 or v > 100 then table.insert(issues, id .. ": stat " .. stat .. " di luar 0..100") end
    end
    if def.Pellets ~= nil and def.Pellets < 2 then table.insert(issues, id .. ": Pellets < 2") end
  end

  for _, util in Config.UTILITIES do
    if not Config.UTIL_PRICES[util.Id] then table.insert(issues, "utilitas " .. util.Id .. ": harga tidak ada") end
    if not Config.UTIL_MAX_LEVEL[util.Id] then table.insert(issues, "utilitas " .. util.Id .. ": max level tidak ada") end
  end

  local text = string.format("Config probe: %d senjata, %d utilitas, %d masalah",
    #Config.WEAPONS, #Config.UTILITIES, #issues)
  if #issues > 0 then
    text = text .. "\\n- " .. table.concat(issues, "\\n- ")
  end
  return text, #issues
`);

console.log(report);
process.exit(problems > 0 ? 1 : 0);
