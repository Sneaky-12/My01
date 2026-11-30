#!/usr/bin/env python3
"""Sinkronkan salinan modul murni ke tests/mock agar unit test tetap valid.

Modul yang disalin: Config, Util, WeaponPhysics (shared) dan RoundMachine
(server/Game). Semua require lokal diarahkan ke "./Nama".
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SHARED = ROOT / "src" / "shared" / "DuelPoint"
SERVER_GAME = ROOT / "src" / "server" / "DuelPoint" / "Game"
MOCK = ROOT / "tests" / "mock"

TARGETS = {
    SHARED / "Config.luau": "Config",
    SHARED / "Util.luau": "Util",
    SHARED / "WeaponPhysics.luau": "WeaponPhysics",
    SERVER_GAME / "RoundMachine.luau": "RoundMachine",
}

for source, name in TARGETS.items():
    text = source.read_text(encoding="utf-8")
    text = text.replace("--!strict\n", "--!nocheck\n")
    text = text.replace("script.Parent.Config", '"./Config"')
    text = text.replace("ReplicatedStorage.DuelPoint.Config", '"./Config"')
    text = text.replace("game:GetService(\"ReplicatedStorage\")", "nil")
    text = text.replace("require(nil)", "require(\"./Config\")")
    text = text.replace("script.Parent.Util", '"./Util"')
    (MOCK / f"{name}.luau").write_text(text, encoding="utf-8")
    print(f"sync {name} <- {source.relative_to(ROOT)}")
