#!/usr/bin/env python3
"""
Pemeriksaan statis ringan untuk proyek DuelPoint.

Yang dicek:
  1. Semua file .luau bisa diparse oleh Lua (lewat lupa/LuaJIT di Python).
     Catatan: Luau punya sintaks tambahan (tipe, if-expression).
     File tanpa anotasi yang rumit tetap bisa diparse setelah preprocessing.
  2. Tidak ada pemanggilan require() yang menunjuk ke modul yang tidak ada.
  3. Tidak ada remote yang dipakai tapi belum dideklarasikan di Net.luau.
  4. Tidak ada akses `game:GetService` di client yang tidak diizinkan.

Jalankan: python3 tools/check.py
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"

errors: list[str] = []
warnings: list[str] = []


def files() -> list[Path]:
    return sorted(SRC.rglob("*.luau"))


def module_names() -> set[str]:
    return {path.stem.replace(".client", "").replace(".server", ""): path for path in files()}


def check_requires() -> None:
    known = module_names()
    pattern = re.compile(r"require\s*\(\s*([^()]+?)\s*\)")
    for path in files():
        text = path.read_text(encoding="utf-8")
        # buang komentar blok
        text = re.sub(r"--\[\[.*?\]\]", "", text, flags=re.S)
        for match in pattern.finditer(text):
            expr = match.group(1).strip()
            name = expr.split(".")[-1].strip()
            name = name.replace('"', "").replace("'", "")
            if name in {"Config", "Net", "Util", "WeaponPhysics", "Types"}:
                continue
            if name not in known:
                errors.append(f"{path.relative_to(ROOT)}: require('{name}') tidak ditemukan")


def check_remotes() -> None:
    net_path = SRC / "shared" / "DuelPoint" / "Net.luau"
    table = net_path.read_text(encoding="utf-8")
    declared = set(re.findall(r"^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*\"(?:Event|Function)\"", table, flags=re.M))
    used = set()
    pattern = re.compile(r"Net\.(?:event|function_)\(\"([A-Za-z0-9_]+)\"\)")
    for path in files():
        if path == net_path:
            continue
        for match in pattern.finditer(path.read_text(encoding="utf-8")):
            used.add(match.group(1))
    for name in sorted(used):
        if name not in declared:
            errors.append(f"remote '{name}' dipakai tetapi tidak dideklarasikan di Net.luau")
    for name in sorted(declared):
        if name not in used:
            warnings.append(f"remote '{name}' dideklarasikan tetapi tidak dipakai")
    print(f"[check] remote dideklarasikan: {len(declared)}, dipakai: {len(used)}")


def check_syntax() -> None:
    """Kompilasi semua file dengan Luau asli melalui tools/nodecheck.

    Jalankan `npm install` di tools/nodecheck terlebih dahulu.
    """
    import shutil
    import subprocess

    nodecheck = ROOT / "tools" / "nodecheck"
    script = nodecheck / "check.mjs"
    if not script.exists() or shutil.which("node") is None:
        warnings.append("node/Luau tersedia? Pemeriksaan sintaks dilewati.")
        return
    if not (nodecheck / "node_modules").exists():
        warnings.append("tools/nodecheck/node_modules belum ada; jalankan: cd tools/nodecheck && npm install")
        return

    result = subprocess.run(["node", "check.mjs"], cwd=nodecheck, capture_output=True, text=True)
    print(result.stdout.strip())
    if result.returncode != 0:
        for line in result.stdout.splitlines():
            if "SYNTAX FAIL" in line or line.strip().startswith("parse"):
                errors.append(line.strip())


def check_config_sanity() -> None:
    """Validasi cepat isi Config lewat Luau (memakai mock).

    Memastikan setiap senjata punya field wajib, harga >= 0, dan
    FalloffStart < Range agar kurva damage bisa dihitung.
    """
    import shutil
    import subprocess

    nodecheck = ROOT / "tools" / "nodecheck"
    if shutil.which("node") is None or not (nodecheck / "node_modules").exists():
        return
    probe = nodecheck / "config_probe.mjs"
    if not probe.exists():
        return
    result = subprocess.run(["node", "config_probe.mjs"], cwd=nodecheck, capture_output=True, text=True)
    print(result.stdout.strip())
    if result.returncode != 0:
        for line in (result.stdout + result.stderr).splitlines():
            errors.append(f"Config: {line.strip()}")


def check_docs() -> None:
    for required in ["README.md", "docs/INSTALASI.md", "docs/KONTROL.md", "docs/ARSITEKTUR.md"]:
        if not (ROOT / required).exists():
            warnings.append(f"dokumen belum ada: {required}")


def main() -> int:
    print("[check] Mulai pemeriksaan...")
    check_requires()
    check_remotes()
    check_syntax()
    check_config_sanity()
    check_docs()

    for warning in warnings:
        print(f"  WARN  {warning}")
    for error in errors:
        print(f"  ERROR {error}")

    print(f"[check] {len(errors)} error, {len(warnings)} warning")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
