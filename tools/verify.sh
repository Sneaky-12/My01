#!/usr/bin/env bash
# Verifikasi lengkap DuelPoint: build, cek statis, kompilasi Luau, dan unit test.
#
# Pemakaian:
#   bash tools/verify.sh
#
# Prasyarat:
#   - python3
#   - node + dependensi: cd tools/nodecheck && npm install

set -euo pipefail
cd "$(dirname "$0")/.."

echo "== 1/5 Sinkronisasi mock untuk test =="
python3 tools/sync_mocks.py

echo
echo "== 2/5 Build bundle single-file =="
python3 tools/build.py

echo
echo "== 3/5 Pemeriksaan statis (require, remote, config) =="
python3 tools/check.py

echo
echo "== 4/5 Unit test logika =="
if [ -d tools/nodecheck/node_modules ]; then
  ( cd tools/nodecheck && node test-runner.mjs ../../tests/round_machine_test.luau )
  ( cd tools/nodecheck && node test-runner.mjs ../../tests/weapon_physics_test.luau )
else
  echo "   SKIP: tools/nodecheck/node_modules belum ada."
  echo "   Jalankan: cd tools/nodecheck && npm install"
fi

echo
echo "== 4a/5 Test mode senyap (Log) =="
(cd tools/nodecheck && node test-runner.mjs ../../tests/log_test.luau | tail -3)

echo
echo "== 4b/5 Validasi file .rbxlx (siap publish tanpa Studio) =="
python3 tests/publish/validate_rbxlx.py

echo
echo "== 5/5 Kompilasi bundle hasil build =="
if [ -d tools/nodecheck/node_modules ]; then
  ( cd tools/nodecheck && node check.mjs ../../dist/DuelPoint_Server.server.luau ../../dist/DuelPoint_Client.client.luau )
fi

echo
echo "SELESAI — semua pemeriksaan lulus."
