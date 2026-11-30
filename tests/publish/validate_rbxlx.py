#!/usr/bin/env python3
"""Validasi file .rbxlx hasil tools/publish.py tanpa jaringan & tanpa Studio.

Dipakai oleh CI untuk memastikan place yang akan diunggah benar-benar berisi
dua script dengan Source lengkap.
"""
from __future__ import annotations

import importlib.util
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def load_publish():
    spec = importlib.util.spec_from_file_location("publish", ROOT / "tools" / "publish.py")
    module = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(module)
    return module


def main() -> int:
    publish = load_publish()
    server = (ROOT / "dist" / "DuelPoint_Server.server.luau").read_text(encoding="utf-8")
    client = (ROOT / "dist" / "DuelPoint_Client.client.luau").read_text(encoding="utf-8")

    xml = publish.build_place(server, client)
    root = ET.fromstring(xml)

    problems: list[str] = []
    services = [item.get("class") for item in root.findall("Item")]
    for required in ("Workspace", "ServerScriptService", "StarterPlayer"):
        if required not in services:
            problems.append(f"service {required} tidak ada")

    scripts = [item for item in root.iter("Item") if item.get("class") in ("Script", "LocalScript")]
    if len(scripts) != 2:
        problems.append(f"jumlah script {len(scripts)}, harus 2")

    for script in scripts:
        source = script.findtext(".//ProtectedString[@name='Source']") or ""
        name = script.findtext(".//string[@name='Name']") or "?"
        if len(source) < 1000:
            problems.append(f"script {name} Source kosong/terlalu pendek ({len(source)} byte)")
        if "DuelPoint" not in source:
            problems.append(f"script {name} tidak memuat kode DuelPoint")

    refs = [item.get("referent") for item in root.iter("Item")]
    if len(refs) != len(set(refs)):
        problems.append("referent duplikat")

    if problems:
        for problem in problems:
            print(f"  ERROR {problem}")
        return 1

    print(f"[rbxlx] OK: {len(refs)} instance, 2 script, {len(xml):,} byte")
    return 0


if __name__ == "__main__":
    sys.exit(main())
