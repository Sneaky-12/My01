#!/usr/bin/env python3
"""
DuelPoint build tool.

Menghasilkan dua skrip siap-tempel untuk Roblox Studio dari struktur src/:
  dist/DuelPoint_Server.server.luau  -> Script di ServerScriptService
  dist/DuelPoint_Client.client.luau  -> LocalScript di StarterPlayerScripts

Cara kerja:
  1. Mengumpulkan semua modul (.luau) dari src/shared, src/server, src/client.
  2. Setiap modul dibungkus loader `__loaders["Nama"] = function() ... end`.
  3. require(...) di semua modul diganti menjadi `require_module("Nama")`.
  4. Bundle menyediakan dua jalur:
       - Jika ReplicatedStorage/DuelPoint ada (Rojo), pakai modul asli.
       - Jika tidak ada (single-file), pakai modul tertanam + folder virtual.
  5. Entry point ditambahkan di akhir.

Jalankan:  python3 tools/build.py
"""

from __future__ import annotations

import json
import re
import subprocess
import sys
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
DIST = ROOT / "dist"

REQUIRE_PATTERN = re.compile(r"require\s*\(\s*([^()]+?)\s*\)")

SHARED_MODULES = ["Config", "Net", "Util", "WeaponPhysics", "Types"]
SHARED_ALIASES = {name: f"rs.DuelPoint.{name}" for name in SHARED_MODULES}

MAIN_FILES = {"Main.server", "Main.client"}


@dataclass
class Module:
    name: str
    path: Path
    source: str
    deps: list[str] = field(default_factory=list)
    is_main: bool = False


def collect(directory: Path) -> dict[str, Module]:
    modules: dict[str, Module] = {}
    if not directory.exists():
        return modules
    for path in sorted(directory.rglob("*.luau")):
        name = path.stem
        modules[name] = Module(
            name=name,
            path=path,
            source=path.read_text(encoding="utf-8"),
            is_main=name in MAIN_FILES,
        )
    return modules


def module_name_from_expression(expression: str) -> str | None:
    """Ambil nama modul terakhir dari ekspresi, mis. script.Parent.Game.RoundMachine."""
    cleaned = expression.strip()
    # Buang pemanggilan GetService/FindFirstChild sederhana bila ada.
    last = re.split(r"[.:]", cleaned)[-1].strip()
    last = last.rstrip(")")
    return last if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", last) else None


def rewrite_requires(module: Module, known: set[str]) -> None:
    deps: list[str] = []

    def replace(match: re.Match[str]) -> str:
        expression = match.group(1).strip()
        name = module_name_from_expression(expression)
        if not name or name not in known or name == module.name:
            return match.group(0)
        if name not in deps:
            deps.append(name)
        return f'require_module("{name}")'

    module.source = REQUIRE_PATTERN.sub(replace, module.source)
    module.deps = deps


def topological(modules: dict[str, Module]) -> list[Module]:
    order: list[Module] = []
    state: dict[str, int] = {}

    def visit(name: str, stack: list[str]) -> None:
        current = state.get(name, 0)
        if current == 2:
            return
        if current == 1:
            raise SystemExit("[build] Siklus require: " + " -> ".join(stack + [name]))
        state[name] = 1
        for dep in modules[name].deps:
            visit(dep, stack + [name])
        state[name] = 2
        order.append(modules[name])

    for name in sorted(modules):
        visit(name, [])
    return order


def git_commit() -> str:
    try:
        return subprocess.check_output(
            ["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, text=True
        ).strip()
    except Exception:
        return "unknown"


BUNDLE_PRELUDE = """--[[
	{title}
	File ini dibuat otomatis oleh tools/build.py — jangan edit langsung.
	Sumber: commit {commit} · {module_count} modul

	CARA PAKAI
	  1. Buka Roblox Studio pada Baseplate baru.
	  2. Buat {instance} bernama "{script_name}" di {location}.
	  3. Tempel seluruh isi file ini.
	  4. Untuk menguji duel, pakai Test > Clients and Servers dengan 2 pemain.
	  5. Tekan Play.

	Semua UI, map, dan sistem dibuat lewat kode — tidak perlu model/aset.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- ============================================================
-- LOADER MODUL
-- ============================================================

local cache = {{}}
local loaders = {{}}

local function require_module(name: string)
	local cached = cache[name]
	if cached ~= nil then
		return cached
	end
	local loader = loaders[name]
	if not loader then
		error("[DuelPoint] Modul tertanam tidak ditemukan: " .. tostring(name))
	end
	local value = loader()
	cache[name] = value
	return value
end

"""

BUNDLE_BODY = """-- ============================================================
-- MODUL
-- ============================================================

"""

BUNDLE_ENTRY = """
-- ============================================================
-- ENTRY POINT
-- ============================================================

{main_source}
"""


def build_bundle(
    title: str,
    instance: str,
    script_name: str,
    location: str,
    modules: dict[str, Module],
    main: Module,
) -> str:
    ordered = topological(modules)

    chunks: list[str] = [
        BUNDLE_PRELUDE.format(
            title=title,
            commit=git_commit(),
            module_count=len(ordered),
            instance=instance,
            script_name=script_name,
            location=location,
        )
    ]
    chunks.append(BUNDLE_BODY)

    for module in ordered:
        source = module.source.replace("--!strict\n", "")
        chunks.append(
            f'loaders["{module.name}"] = function()\n'
            f"-- ==== modul: {module.name} ({module.path.relative_to(ROOT)}) ====\n"
            f"{source}\n"
            f"end\n\n"
        )

    main_source = main.source.replace("--!strict\n", "")
    # Tandai mode bundle: satu deklarasi global lokal sebelum kode entry point.
    main_source = "local ___bundled = true\n\n" + main_source
    chunks.append(BUNDLE_ENTRY.format(main_source=main_source))
    return "".join(chunks)


def main() -> int:
    shared = collect(SRC / "shared" / "DuelPoint")
    server = collect(SRC / "server" / "DuelPoint")
    client = collect(SRC / "client" / "DuelPoint")

    all_modules: dict[str, Module] = {}
    for group in (shared, server, client):
        for name, module in group.items():
            if module.is_main:
                continue
            if name in all_modules:
                raise SystemExit(f"[build] Nama modul duplikat: {name}")
            all_modules[name] = module

    known = set(all_modules) | set(SHARED_MODULES)
    for module in all_modules.values():
        rewrite_requires(module, known)

    server_main = server["Main.server"]
    client_main = client["Main.client"]
    rewrite_requires(server_main, known)
    rewrite_requires(client_main, known)

    DIST.mkdir(exist_ok=True)

    server_bundle = build_bundle(
        title="DuelPoint — SERVER (single file)",
        instance="Script",
        script_name="DuelPointServer",
        location="ServerScriptService",
        modules=all_modules,
        main=server_main,
    )
    client_bundle = build_bundle(
        title="DuelPoint — CLIENT (single file)",
        instance="LocalScript",
        script_name="DuelPointClient",
        location="StarterPlayer > StarterPlayerScripts",
        modules=all_modules,
        main=client_main,
    )

    (DIST / "DuelPoint_Server.server.luau").write_text(server_bundle, encoding="utf-8")
    (DIST / "DuelPoint_Client.client.luau").write_text(client_bundle, encoding="utf-8")

    rojo = {
        "name": "DuelPoint",
        "tree": {
            "$className": "DataModel",
            "ReplicatedStorage": {
                "$className": "ReplicatedStorage",
                "DuelPoint": {"$path": "src/shared/DuelPoint"},
            },
            "ServerScriptService": {
                "$className": "ServerScriptService",
                "DuelPoint": {"$path": "src/server/DuelPoint"},
            },
            "StarterPlayer": {
                "$className": "StarterPlayer",
                "StarterPlayerScripts": {
                    "$className": "StarterPlayerScripts",
                    "DuelPoint": {"$path": "src/client/DuelPoint"},
                },
            },
        },
    }
    (ROOT / "default.project.json").write_text(json.dumps(rojo, indent=2) + "\n", encoding="utf-8")

    total = sum(module.source.count("\n") + 1 for module in all_modules.values())
    print("[build] Modul:")
    for module in sorted(all_modules.values(), key=lambda m: m.name):
        print(f"  - {module.name:<16} {module.source.count(chr(10)) + 1:>5} baris")
    print(f"[build] Total baris modul : {total}")
    print(f"[build] Server bundle     : dist/DuelPoint_Server.server.luau ({server_bundle.count(chr(10)) + 1} baris)")
    print(f"[build] Client bundle     : dist/DuelPoint_Client.client.luau ({client_bundle.count(chr(10)) + 1} baris)")
    print("[build] Project Rojo      : default.project.json")
    return 0


if __name__ == "__main__":
    sys.exit(main())
